#' Branches on the server
#'
#' Local branches are your own; the *server's* copies are shared. These
#' commands change the server's.
#'
#' * `git.branch_delete_remote()` deletes a branch from GitHub or GitLab, for
#'   example after its merge request is merged. Your local copy is untouched.
#'   easygit first checks whether the branch has commits that are not in the
#'   default branch. If it does, the question lists them, and if no local
#'   branch of yours holds them either, it asks twice, because they would be
#'   gone for good. Git refuses the deletion if the branch tip changes
#'   after this check.
#' * `git.project_default_branch()` shows the project's default branch (the one
#'   new clones check out and new requests target), or changes it.
#' * `git.branch_rename(server = TRUE)` (see [git.remote_rename()]) renames a
#'   branch on both sides, including moving the default branch.
#'
#' The server refuses to delete a *protected* branch, or the default branch;
#' easygit reports what it said and where to change the setting.
#'
#' @param name Branch to delete on the server.
#' @param branch Branch to make the default. `NULL` just shows the current one.
#' @param remote Name of the remote (usually `"origin"`). `NULL` uses the
#'   branch's own remote.
#' @param confirm Set to `FALSE` to skip the confirmation question (scripts).
#' @param repo Path to the repository.
#'
#' @return `git.branch_delete_remote()` invisibly returns `TRUE` when the
#'   branch was removed. `git.project_default_branch()` returns the (new)
#'   default branch's name.
#' @family branching
#' @export
#' @examples
#' \dontrun{
#' git.branch_delete_remote("feature-trend-figure")
#' git.project_default_branch("main")
#' }
git.branch_delete_remote <- function(
  name,
  remote = NULL,
  confirm = TRUE,
  repo = "."
) {
  root <- repo_root(repo)
  info <- repo_info(root)
  remotes <- gert::git_remote_list(repo = root)
  if (nrow(remotes) == 0) {
    cli::cli_abort("This repository has no remote.")
  }
  if (missing(name)) {
    name <- NULL
  }
  if (!is.character(name) || length(name) != 1 || !nzchar(name)) {
    cli::cli_abort(c(
      "Say which branch to delete on the server.",
      "i" = "For example {.code git.branch_delete_remote(\"old-idea\")}."
    ))
  }
  target <- remote %||% default_remote(info, remotes)
  on_server <- tryCatch(
    gert_remote_ls(remote = target, verbose = FALSE, repo = root),
    error = function(e) explain_error(e, "look at the server's branches")
  )
  if (!paste0("refs/heads/", name) %in% on_server$ref) {
    cli::cli_abort(c(
      "{.field {target}} has no branch called {.field {name}}.",
      "i" = "It may already be gone: {.code git.fetch()} refreshes your view."
    ))
  }
  ctx <- tryCatch(provider_context(root, target), error = function(e) NULL)
  default <- if (is.null(ctx)) {
    NA_character_
  } else {
    tryCatch(server_default_branch(ctx), error = function(e) NA_character_)
  }
  if (is.na(default)) {
    head_ref <- on_server$symref[on_server$ref == "HEAD"]
    if (length(head_ref) == 1 && !is.na(head_ref)) {
      default <- sub("^refs/heads/", "", head_ref)
    }
  }
  if (identical(default, name)) {
    cli::cli_abort(c(
      "{.field {name}} is the project's default branch, so it cannot be deleted.",
      "i" = "Make another branch the default first: {.code git.project_default_branch(\"other\")}."
    ))
  }
  tip <- on_server$oid[on_server$ref == paste0("refs/heads/", name)]
  work <- server_branch_unmerged(root, target, tip, default)
  local_copy <- name %in% gert::git_branch_list(local = TRUE, repo = root)$name
  base <- paste0(
    "delete the branch ",
    name,
    " from ",
    target,
    " for everyone. Any open merge or pull request from it will be closed"
  )
  if (nrow(work$unmerged) == 0) {
    what <- paste0(
      base,
      if (!is.na(default)) paste0(". Its work is already in ", default),
      if (local_copy) ". Your own copy is untouched"
    )
    details <- NULL
    level <- 1L
  } else if (length(work$kept_in)) {
    what <- paste0(
      base,
      ". It has ",
      nrow(work$unmerged),
      " commit(s) not merged into ",
      if (is.na(default)) "the default branch" else default,
      ", but your local branch ",
      work$kept_in[1],
      " still has them"
    )
    details <- commit_lines(work$unmerged)
    level <- 1L
  } else {
    what <- paste0(
      base,
      " and LOSE ",
      nrow(work$unmerged),
      " commit(s) that are not merged anywhere and are not on your computer"
    )
    details <- commit_lines(work$unmerged)
    level <- 2L
  }
  confirm_action(
    what = what,
    details = details,
    level = level,
    confirm = confirm
  )
  ok <- delete_server_branch(root, target, name, tip)
  invisible(ok)
}

# Which commits on the server branch at `tip` are not in the default branch,
# and which local branches (if any) still hold all of them.
server_branch_unmerged <- function(root, remote, tip, default) {
  tryCatch(
    gert_fetch(remote = remote, verbose = FALSE, repo = root),
    error = function(e) {
      cli::cli_abort(c(
        "Could not download {.field {remote}}'s branches to check for unmerged work, so nothing was deleted.",
        "x" = conditionMessage(e)
      ))
    }
  )
  base_ref <- if (is.na(default)) {
    NULL
  } else {
    paste0("refs/remotes/", remote, "/", default)
  }
  n <- if (is.null(base_ref)) {
    NA_integer_
  } else {
    ab <- tryCatch(
      gert::git_ahead_behind(upstream = base_ref, ref = tip, repo = root),
      error = function(e) NULL
    )
    if (is.null(ab)) NA_integer_ else as.integer(ab$ahead)
  }
  if (is.na(n)) {
    # No default branch to compare with: treat every commit as unmerged unless
    # a local branch holds it, which is the cautious reading.
    n <- nrow(gert::git_log(ref = tip, max = 1000L, repo = root))
  }
  unmerged <- if (n > 0) {
    gert::git_log(ref = tip, max = n, repo = root)
  } else {
    tibble::tibble(commit = character(), message = character())
  }
  local <- gert::git_branch_list(local = TRUE, repo = root)
  kept_in <- local$name[vapply(
    local$commit,
    function(commit) {
      isTRUE(identical(commit, tip)) ||
        isTRUE(tryCatch(
          gert::git_commit_descendant_of(
            ancestor = tip,
            ref = commit,
            repo = root
          ),
          error = function(e) FALSE
        ))
    },
    logical(1)
  )]
  list(unmerged = unmerged, kept_in = kept_in)
}

commit_lines <- function(log) {
  paste0(
    short_id(log$commit),
    " ",
    first_line(log$message),
    if ("author" %in% names(log)) {
      paste0(" (", sub(" <.*$", "", log$author), ")")
    }
  )
}

#' @rdname git.branch_delete_remote
#' @export
git.project_default_branch <- function(
  branch = NULL,
  confirm = TRUE,
  repo = ".",
  remote = NULL
) {
  ctx <- provider_context(repo, remote)
  current <- server_default_branch(ctx)
  if (is.null(branch)) {
    return(current)
  }
  if (!is.character(branch) || length(branch) != 1 || !nzchar(branch)) {
    cli::cli_abort("{.arg branch} must be a branch name.")
  }
  if (identical(branch, current)) {
    cli::cli_alert_success("{.field {branch}} is already the default branch.")
    return(invisible(branch))
  }
  confirm_action(
    what = paste0(
      "change the default branch of ",
      ctx$path,
      " from ",
      current,
      " to ",
      branch,
      ". New clones will check it out, and new merge or pull requests will target it"
    ),
    confirm = confirm
  )
  set_server_default_branch(ctx, branch)
  cli::cli_alert_success(
    "The default branch of {.field {ctx$path}} is now {.field {branch}}."
  )
  invisible(branch)
}

# The commit at `branch` on the server, or NA if it is not there. Stops if the
# local branch lacks commits the server has, which deleting it would lose.
server_tip_we_hold <- function(
  root,
  remote,
  branch,
  call = rlang::caller_env()
) {
  fetch_quietly(root, remote)
  tip <- server_branch_sha(root, remote, branch)
  if (is.na(tip)) {
    return(tip)
  }
  mine <- gert::git_commit_id(paste0("refs/heads/", branch), repo = root)
  held <- identical(tip, mine) ||
    isTRUE(tryCatch(
      gert::git_commit_descendant_of(ancestor = tip, ref = mine, repo = root),
      error = function(e) FALSE
    ))
  if (!held) {
    cli::cli_abort(
      c(
        "{.field {remote}} has commits on {.field {branch}} that your copy does not, and renaming would delete them there. Nothing was changed.",
        "i" = "Switch to that branch, bring them in with {.code git.pull()}, then rename it."
      ),
      call = call
    )
  }
  tip
}

# Publish `new`, move the project's default branch if it was `old`, and delete
# `old` on the server, reporting each step.
rename_on_server <- function(root, target, old, new, tip) {
  tryCatch(
    gert_push(
      remote = target,
      refspec = paste0("refs/heads/", new, ":refs/heads/", new),
      set_upstream = TRUE,
      verbose = FALSE,
      repo = root
    ),
    error = function(e) explain_error(e, "publish the renamed branch")
  )
  cli::cli_alert_success("Published {.field {new}} to {.field {target}}.")

  if (is.na(tip)) {
    cli::cli_alert_info(
      "{.field {old}} was not on {.field {target}}, so there is nothing to delete there."
    )
    return(invisible(FALSE))
  }
  ctx <- tryCatch(provider_context(root, target), error = function(e) NULL)
  if (is.null(ctx)) {
    cli::cli_alert_info(
      "easygit could not ask this server about its default branch. If {.field {old}} was the default, change it in the project's settings, then delete {.field {old}}."
    )
    return(invisible(FALSE))
  }
  if (identical(server_default_branch(ctx), old)) {
    set_server_default_branch(ctx, new)
    cli::cli_alert_success(
      "The project's default branch is now {.field {new}}."
    )
  }
  invisible(delete_server_branch(root, target, old, tip))
}

delete_server_branch <- function(root, target, name, tip) {
  tryCatch(
    {
      push_with_lease(root, target, name, tip, delete = TRUE)
      cli::cli_alert_success("Deleted {.field {name}} from {.field {target}}.")
      TRUE
    },
    error = function(e) {
      cli::cli_alert_warning(
        "{.field {target}} would not delete {.field {name}}: {conditionMessage(e)}"
      )
      cli::cli_alert_info(
        "It may be protected, or be the default branch. Change that in the project's settings."
      )
      FALSE
    }
  )
}

server_default_branch <- function(ctx) {
  endpoint <- if (ctx$provider == "github") "/repos/" else "/projects/"
  rec <- api_call(ctx, paste0(endpoint, ctx$project_id))
  pick(rec, "default_branch", .default = NA_character_)
}

set_server_default_branch <- function(ctx, branch) {
  if (ctx$provider == "github") {
    api_call(
      ctx,
      paste0("/repos/", ctx$project_id),
      method = "PATCH",
      body = list(default_branch = branch)
    )
  } else {
    api_call(
      ctx,
      paste0("/projects/", ctx$project_id),
      method = "PUT",
      body = list(default_branch = branch)
    )
  }
  invisible(branch)
}
