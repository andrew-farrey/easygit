#' A status report on how this repository is set up
#'
#' `git.sitrep()` ("situation report") answers the questions that cause most
#' early trouble: *who does Git think I am? Where does this repository push
#' to? Is that my project, someone else's, or my fork of someone else's? Do I
#' have permission to push? Is each branch following the branch I expect?*
#'
#' For every remote it works out, by asking the server (you must be signed in;
#' see [git.auth()]), which of these situations you are in:
#'
#' * **ours**: you can push to it. Either it is yours or you collaborate on it.
#' * **theirs**: you can read it but not push. To contribute, fork it with
#'   [git.project_fork()] first.
#' * **fork**: it is a copy of another project (the `fork_of` column). The
#'   convention is to name your fork `origin` and the original `upstream`;
#'   [git.fork_sync()] keeps them in step.
#' * **unknown**: not signed in, or the server could not be reached.
#'
#' It works the same for GitHub and GitLab.
#'
#' @param check Ask the server about each remote. Set `FALSE` to work offline
#'   (the `role` columns will be `NA`).
#' @param repo Path to the repository.
#'
#' @return A tibble with one row per remote: `remote`, `host`, `provider`,
#'   `protocol` (`"https"` or `"ssh"`), `project`, `role`, `can_push`,
#'   `fork_of`. Printing it also shows your identity and branch tracking.
#' @family provider
#' @export
#' @examples
#' repo <- git.sandbox(remote = TRUE)
#' git.sitrep(check = FALSE, repo = repo)
git.sitrep <- function(check = TRUE, repo = ".") {
  root <- repo_root(repo)
  info <- repo_info(root)
  remotes <- gert::git_remote_list(repo = root)
  rows <- lapply(seq_len(nrow(remotes)), function(i) {
    parsed <- parse_remote_url(remotes$url[i])
    provider <- if (is.null(parsed)) {
      "other"
    } else {
      resolve_provider(parsed$host, probe = FALSE)
    }
    row <- tibble::tibble(
      remote = remotes$name[i],
      host = if (is.null(parsed)) NA_character_ else parsed$host,
      provider = provider,
      protocol = if (is.null(parsed)) {
        NA_character_
      } else if (parsed$scheme %in% c("http", "https")) {
        "https"
      } else {
        "ssh"
      },
      project = if (is.null(parsed)) NA_character_ else parsed$path,
      role = "unknown",
      can_push = NA,
      fork_of = NA_character_
    )
    if (isTRUE(check) && provider %in% c("github", "gitlab")) {
      rec <- tryCatch(
        {
          ctx <- provider_context(root, remotes$name[i])
          endpoint <- if (provider == "github") "/repos/" else "/projects/"
          api_call(ctx, paste0(endpoint, ctx$project_id))
        },
        error = function(e) NULL
      )
      if (!is.null(rec)) {
        role <- project_role(rec, provider)
        row$role <- role$role
        row$can_push <- role$can_push
        row$fork_of <- role$fork_of
      }
    }
    row
  })
  out <- if (length(rows)) do.call(rbind, rows) else empty_sitrep()
  who <- suppressMessages(git.identity(repo = root))
  structure(
    out,
    class = c("easygit_sitrep", class(out)),
    identity = who,
    branch = info$branch,
    upstream = info$upstream,
    default_branch_setting = tryCatch(
      gert::git_config_global_get("init.defaultBranch"),
      error = function(e) NA_character_
    )
  )
}

empty_sitrep <- function() {
  tibble::tibble(
    remote = character(),
    host = character(),
    provider = character(),
    protocol = character(),
    project = character(),
    role = character(),
    can_push = logical(),
    fork_of = character()
  )
}

# Is this project ours, theirs or a fork, from the provider's own record?
project_role <- function(rec, provider) {
  if (provider == "github") {
    fork <- isTRUE(pick(rec, "fork", .default = FALSE))
    can_push <- isTRUE(pick(rec, "permissions", "push", .default = FALSE))
    parent <- pick(rec, "parent", "full_name", .default = NA_character_)
  } else {
    parent <- pick(
      rec,
      "forked_from_project",
      "path_with_namespace",
      .default = NA_character_
    )
    fork <- !is.na(parent)
    levels <- c(
      pick(rec, "permissions", "project_access", "access_level", .default = 0),
      pick(rec, "permissions", "group_access", "access_level", .default = 0)
    )
    can_push <- max(as.numeric(levels), na.rm = TRUE) >= 30
  }
  list(
    role = if (fork) {
      "fork"
    } else if (can_push) {
      "ours"
    } else {
      "theirs"
    },
    can_push = can_push,
    fork_of = if (fork) parent else NA_character_
  )
}

#' @export
print.easygit_sitrep <- function(x, ...) {
  who <- attr(x, "identity")
  name <- if (is.null(who$name) || is.na(who$name)) "(not set)" else who$name
  email <- if (is.null(who$email) || is.na(who$email)) {
    "(not set)"
  } else {
    who$email
  }
  cli::cat_line(cli::style_bold("You"))
  cli::cat_line("  Git thinks you are ", name, " <", email, ">")
  setting <- attr(x, "default_branch_setting")
  if (!is.null(setting) && !is.na(setting)) {
    cli::cat_line("  New repositories start on: ", setting)
  }
  cli::cat_line()
  branch <- attr(x, "branch")
  cli::cat_line(cli::style_bold("This repository"))
  if (is.na(branch)) {
    cli::cat_line("  No commits yet.")
  } else {
    up <- attr(x, "upstream")
    cli::cat_line(
      "  On branch ",
      branch,
      ", ",
      if (is.na(up)) {
        "not following a remote branch (git.push() will publish it)"
      } else {
        paste0("following ", up)
      }
    )
  }
  cli::cat_line()
  cli::cat_line(cli::style_bold("Remotes"))
  if (nrow(x) == 0) {
    cli::cat_line(
      "  None. Add one with git.remote_add(), or create a project with git.project_new()."
    )
    return(invisible(x))
  }
  for (i in seq_len(nrow(x))) {
    role <- switch(
      x$role[i],
      ours = cli::col_green("ours: you can push"),
      theirs = cli::col_yellow("theirs: read-only; fork it to contribute"),
      fork = cli::col_cyan(paste0(
        "fork of ",
        x$fork_of[i],
        if (isTRUE(x$can_push[i])) "" else " (no push access)"
      )),
      cli::col_silver("role unknown (sign in with git.auth() to find out)")
    )
    cli::cat_line(
      "  ",
      format(x$remote[i], width = 9),
      " ",
      x$project[i],
      " on ",
      x$host[i],
      " (",
      x$provider[i],
      ", ",
      x$protocol[i],
      "): ",
      role
    )
  }
  forks <- x[x$role == "fork" & x$remote != "upstream", , drop = FALSE]
  if (nrow(forks) && !"upstream" %in% x$remote) {
    cli::cat_line()
    cli::cat_line(cli::format_inline(
      "{cli::symbol$info} {.field {forks$remote[1]}} is a fork but there is no {.field upstream} remote. {.code git.fork_sync()} adds it and keeps your copy current."
    ))
  }
  invisible(x)
}
