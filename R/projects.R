#' Create, find, fork and delete projects on GitHub or GitLab
#'
#' A **project** (GitLab) or **repository** (GitHub) is the copy of your work
#' that lives on the server. These commands manage them without opening a web
#' page, with the same vocabulary on both. `git.repo_new()` and friends are
#' aliases for people who think in GitHub terms.
#'
#' * `git.project_new()` creates an empty project on the server and, when you
#'   run it inside a local repository, connects the two (and can push your
#'   work up). This is how you move a repository onto a GitLab server.
#' * `git.project_list()` lists the projects you can reach.
#' * `git.project_fork()` copies someone else's project into your own space.
#' * `git.project_delete()` permanently deletes a project from the server. It
#'   is the most dangerous command in easygit, so it asks twice and makes you
#'   type the project's name.
#'
#' Which server? Give `host`, for example `"git.mycompany.com"`, `"gitlab.com"`
#' or `"github.com"`. If you are signed in to only one server, that one is used;
#' otherwise easygit asks. Every command that changes something names the
#' server in its question, so you cannot create a project in the wrong place by
#' accident.
#'
#' @section GitHub and GitLab differences:
#' * **Where it goes.** `group` is a GitLab *group* (or a subgroup path such as
#'   `"lab/team"`) or a GitHub *organization*. Leave it out for your own
#'   account.
#' * **Visibility.** `"private"` (only people you invite), `"public"` (anyone).
#'   `"internal"` means "any signed-in user of this server": GitLab has it
#'   everywhere, GitHub only for organizations on GitHub Enterprise.
#' * **Tokens.** GitLab needs the `api` permission; GitHub needs `repo`
#'   (and `delete_repo` to delete).
#' * **Deleting.** GitHub deletes immediately. GitLab may keep a project for a
#'   grace period first, depending on the server's settings.
#'
#' See `vignette("github-gitlab")` for the full comparison.
#'
#' @param name Name of the new project. When you run `git.project_new()` inside
#'   a local repository and leave this out, the folder's name is used.
#' @param description One line saying what it is for.
#' @param visibility `"private"` (the default), `"internal"` or `"public"`.
#' @param group GitLab group (or `"group/subgroup"`) or GitHub organization to
#'   create or fork into. `NULL` means your own account. See [git.group_new()]
#'   to create a GitLab group or subgroup, and [git.group_list()] to see where
#'   you can work.
#' @param host Server name, for example `"git.mycompany.com"`.
#' @param readme Create the project with a starter README. Leave `FALSE` if you
#'   are about to push an existing repository into it (the usual case).
#' @param connect Inside a local repository: add the new project as its
#'   `origin` remote (or as `"gitlab"` / `"github"` if `origin` is taken).
#' @param push Also push the current branch to the new project. Needs
#'   `connect = TRUE` and at least one commit.
#' @param project The project to act on, as `"group/name"` (GitLab) or
#'   `"owner/name"` (GitHub), on `host`. `NULL` means the project the current
#'   repository's remote points at.
#' @param search Only list projects whose name or description contains this.
#' @param n How many projects to list.
#' @param confirm Set to `FALSE` to skip the confirmation question (scripts).
#' @param repo Path to the local repository.
#' @param remote Remote name or project address, when `project` is `NULL`.
#'
#' @return `git.project_new()` and `git.project_fork()` invisibly return a
#'   one-row tibble describing the project: `provider`, `host`, `project`,
#'   `default_branch`, `visibility`, `url`, `clone_url` and the provider's full
#'   record in `raw`. `git.project_list()` returns a tibble with one row per
#'   project. `git.project_delete()` invisibly returns `TRUE`.
#' @family provider
#' @export
#' @examples
#' \dontrun{
#' # Move the repository you are in onto your company's GitLab:
#' git.auth("git.mycompany.com")
#' git.project_new("analysis-2026", group = "epi-lab", host = "git.mycompany.com",
#'                 push = TRUE)
#'
#' # The same thing on GitHub:
#' git.project_new("analysis-2026", host = "github.com", push = TRUE)
#'
#' git.project_list(search = "analysis", host = "git.mycompany.com")
#' }
git.project_new <- function(
  name,
  description = "",
  visibility = c("private", "internal", "public"),
  group = NULL,
  host = NULL,
  readme = FALSE,
  connect = TRUE,
  push = FALSE,
  confirm = TRUE,
  repo = "."
) {
  visibility <- rlang::arg_match(visibility)
  root <- tryCatch(gert::git_find(repo), error = function(e) NULL)
  if (missing(name)) {
    name <- if (is.null(root)) NULL else basename(root)
  }
  check_project_name(name)
  check_text(description, "description")
  if (isTRUE(push) && !isTRUE(connect)) {
    cli::cli_abort("{.code push = TRUE} needs {.code connect = TRUE}.")
  }
  ctx <- server_context(host)
  if (ctx$provider == "github" && visibility == "internal" && is.null(group)) {
    cli::cli_abort(c(
      "GitHub only has {.val internal} projects inside organizations on GitHub Enterprise.",
      "i" = "Use {.code visibility = \"private\"}, or name the organization with {.arg group}."
    ))
  }
  where <- if (is.null(group)) {
    "your own account"
  } else {
    paste0(if (ctx$provider == "gitlab") "group " else "organization ", group)
  }
  what <- paste0(
    "create a ",
    visibility,
    " project called '",
    name,
    "' in ",
    where,
    " on ",
    ctx$host,
    switch(
      visibility,
      public = ". Anyone on the internet will be able to see it",
      internal = ". Everyone with an account on this server will be able to see it",
      ""
    )
  )
  details <- c(
    if (!is.null(root) && connect) {
      paste0("It will be connected to the repository in ", root)
    },
    if (isTRUE(push)) "Your current branch will be pushed to it"
  )
  confirm_action(what = what, details = details, confirm = confirm)

  if (ctx$provider == "gitlab") {
    body <- list(
      name = name,
      description = description,
      visibility = visibility,
      initialize_with_readme = isTRUE(readme)
    )
    if (!is.null(group)) {
      ns <- api_call(
        ctx,
        paste0("/namespaces/", utils::URLencode(group, reserved = TRUE))
      )
      body$namespace_id <- pick(ns, "id")
    }
    rec <- api_call(ctx, "/projects", method = "POST", body = body)
  } else {
    body <- list(
      name = name,
      description = description,
      auto_init = isTRUE(readme)
    )
    if (is.null(group)) {
      body$private <- visibility == "private"
      endpoint <- "/user/repos"
    } else {
      body$private <- visibility == "private"
      if (visibility == "internal") {
        body$visibility <- "internal"
      }
      endpoint <- paste0("/orgs/", group, "/repos")
    }
    rec <- api_call(ctx, endpoint, method = "POST", body = body)
  }
  out <- project_row(ctx, rec)
  cli::cli_alert_success(
    "Created {.field {out$project}} on {.field {ctx$host}}: {.url {out$url}}"
  )

  if (isTRUE(connect) && !is.null(root)) {
    remote_name <- connect_new_project(root, ctx, out$clone_url)
    if (isTRUE(push) && !is.na(remote_name)) {
      push_new_project(root, remote_name, ctx$host)
    } else if (!is.na(remote_name)) {
      cli::cli_alert_info(
        "Upload your work with {.code git.push(remote = \"{remote_name}\")}."
      )
    }
  } else if (is.null(root)) {
    cli::cli_alert_info(
      "Download it with {.code git.clone(\"{out$clone_url}\")}."
    )
  }
  invisible(out)
}

#' @rdname git.project_new
#' @export
git.project_list <- function(
  search = NULL,
  group = NULL,
  n = 30,
  host = NULL
) {
  ctx <- server_context(host)
  if (ctx$provider == "gitlab") {
    endpoint <- if (is.null(group)) {
      "/projects"
    } else {
      paste0("/groups/", utils::URLencode(group, reserved = TRUE), "/projects")
    }
    items <- api_list(
      ctx,
      endpoint,
      query = list(
        membership = if (is.null(group)) "true",
        include_subgroups = if (!is.null(group)) "true",
        search = search,
        order_by = "last_activity_at",
        sort = "desc"
      ),
      n = n
    )
  } else {
    endpoint <- if (is.null(group)) {
      "/user/repos"
    } else {
      paste0("/orgs/", group, "/repos")
    }
    # GitHub's list endpoints cannot search, so fetch a good number and filter.
    items <- api_list(
      ctx,
      endpoint,
      query = list(
        affiliation = if (is.null(group)) {
          "owner,collaborator,organization_member"
        },
        sort = "pushed"
      ),
      n = if (is.null(search)) n else max(n, 300L)
    )
    if (!is.null(search) && length(items)) {
      hay <- paste(pick_chr(items, "full_name"), pick_chr(items, "description"))
      items <- items[grepl(tolower(search), tolower(hay), fixed = TRUE)]
      items <- utils::head(items, n)
    }
  }
  out <- tibble::tibble(
    project = pick_chr(
      items,
      if (ctx$provider == "gitlab") "path_with_namespace" else "full_name"
    ),
    visibility = vapply(items, visibility_of, character(1), ctx = ctx),
    default_branch = pick_chr(items, "default_branch"),
    updated = as_time(pick_chr(
      items,
      if (ctx$provider == "gitlab") "last_activity_at" else "pushed_at"
    )),
    description = pick_chr(items, "description"),
    url = pick_chr(
      items,
      if (ctx$provider == "gitlab") "web_url" else "html_url"
    ),
    provider = rep(ctx$provider, length(items)),
    raw = items
  )
  structure(out, class = c("easygit_projects", class(out)), host = ctx$host)
}

#' @export
print.easygit_projects <- function(x, ...) {
  if (nrow(x) == 0) {
    cli::cat_line("No projects found.")
    return(invisible(x))
  }
  width <- min(max(nchar(x$project)), 50L)
  for (i in seq_len(nrow(x))) {
    cli::cat_line(
      format(x$project[i], width = width),
      " ",
      format(x$visibility[i], width = 8),
      " ",
      cli::col_silver(format(fmt_ago(x$updated[i]), width = 11)),
      if (!is.na(x$description[i]) && nzchar(x$description[i])) {
        cli::col_silver(paste0(" ", substr(x$description[i], 1, 50)))
      }
    )
  }
  invisible(x)
}

#' @rdname git.project_new
#' @export
git.project_fork <- function(
  project = NULL,
  group = NULL,
  host = NULL,
  confirm = TRUE,
  repo = ".",
  remote = NULL
) {
  ctx <- project_context(project, host, repo, remote)
  confirm_action(
    what = paste0(
      "copy ",
      ctx$path,
      " on ",
      ctx$host,
      " into ",
      if (is.null(group)) "your own account" else group,
      " (a fork)"
    ),
    confirm = confirm
  )
  if (ctx$provider == "gitlab") {
    body <- if (is.null(group)) list() else list(namespace_path = group)
    rec <- api_call(
      ctx,
      paste0("/projects/", ctx$project_id, "/fork"),
      method = "POST",
      body = if (length(body)) body
    )
  } else {
    body <- if (is.null(group)) list() else list(organization = group)
    rec <- api_call(
      ctx,
      paste0("/repos/", ctx$project_id, "/forks"),
      method = "POST",
      body = if (length(body)) body
    )
  }
  out <- project_row(ctx, rec)
  cli::cli_alert_success(
    "Forked into {.field {out$project}}: {.url {out$url}}"
  )
  cli::cli_alert_info(
    "The copy can take a few seconds to appear. Then: {.code git.clone(\"{out$clone_url}\")}."
  )
  invisible(out)
}

#' @rdname git.project_new
#' @export
git.project_delete <- function(
  project = NULL,
  host = NULL,
  confirm = TRUE,
  repo = ".",
  remote = NULL
) {
  ctx <- project_context(project, host, repo, remote)
  confirm_action(
    what = paste0(
      "PERMANENTLY DELETE the project ",
      ctx$path,
      " from ",
      ctx$host,
      ", with its history, issues and ",
      if (ctx$provider == "gitlab") "merge requests" else "pull requests"
    ),
    details = "Copies on other computers are not affected, but the server's copy is gone.",
    level = 2L,
    confirm = confirm
  )
  if (!isFALSE(confirm)) {
    typed <- trimws(read_answer(paste0(
      "Type the project's full name (",
      ctx$path,
      ") to delete it: "
    )))
    if (!identical(typed, ctx$path)) {
      cli::cli_abort(
        "That is not the project's name. Canceled. Nothing was changed."
      )
    }
  }
  endpoint <- paste0(
    if (ctx$provider == "gitlab") "/projects/" else "/repos/",
    ctx$project_id
  )
  api_call(ctx, endpoint, method = "DELETE")
  cli::cli_alert_success(
    "Deleted {.field {ctx$path}} from {.field {ctx$host}}."
  )
  if (ctx$provider == "gitlab") {
    cli::cli_alert_info(
      "Some GitLab servers keep deleted projects for a grace period before removing them for good."
    )
  }
  invisible(TRUE)
}

#' @rdname git.project_new
#' @export
git.repo_new <- git.project_new

#' @rdname git.project_new
#' @export
git.repo_list <- git.project_list

#' @rdname git.project_new
#' @export
git.repo_fork <- git.project_fork

#' @rdname git.project_new
#' @export
git.repo_delete <- git.project_delete

# Helpers ----------------------------------------------------------------------

# Where to send a request that is not about one particular project yet: the
# server, its kind, and the signed-in token.
server_context <- function(host = NULL, call = rlang::caller_env()) {
  if (is.null(host)) {
    host <- pick_auth_host(only_signed_in = TRUE, call = call)
  }
  host <- clean_host(host)
  provider <- resolve_or_ask(host, call = call)
  if (provider == "other") {
    cli::cli_abort(
      c(
        "easygit could not tell whether {.field {host}} is GitLab or GitHub.",
        "i" = "If it is an internal server, connect to the VPN and try again.",
        "i" = "Or tell easygit once (it remembers): {.code git.provider(\"{host}\", \"gitlab\")}."
      ),
      call = call
    )
  }
  tok <- auth_token(host)
  if (is.null(tok)) {
    cli::cli_abort(
      c(
        "You are not signed in to {.field {host}}.",
        "i" = "Run {.code git.auth(\"{host}\")} first."
      ),
      call = call
    )
  }
  list(
    host = host,
    port = NA_character_,
    provider = provider,
    token = tok$token,
    api = api_base(host, provider),
    authority = host,
    project_id = "that"
  )
}

# The project a command is about: named explicitly ("group/name" on `host`), or
# the one the repository's remote points at.
project_context <- function(
  project,
  host,
  repo,
  remote,
  call = rlang::caller_env()
) {
  if (is.null(project)) {
    return(provider_context(repo, remote, call = call))
  }
  if (!is.character(project) || length(project) != 1 || !grepl("/", project)) {
    cli::cli_abort(
      c(
        "{.arg project} should look like {.val group/name}.",
        "i" = "For example {.code project = \"epi-lab/analysis-2026\"}."
      ),
      call = call
    )
  }
  ctx <- server_context(host, call = call)
  path <- gsub("^/+|/+$|[.]git$", "", project)
  ctx$path <- path
  ctx$web <- paste0("https://", ctx$authority, "/", path)
  ctx$project_id <- if (ctx$provider == "gitlab") {
    utils::URLencode(path, reserved = TRUE)
  } else {
    path
  }
  ctx
}

visibility_of <- function(rec, ctx) {
  v <- pick(rec, "visibility", .default = NA_character_)
  if (!is.na(v)) {
    return(as.character(v))
  }
  if (ctx$provider == "github") {
    if (isTRUE(pick(rec, "private"))) "private" else "public"
  } else {
    NA_character_
  }
}

# One-row summary of a project record, same shape for both providers.
project_row <- function(ctx, rec) {
  gitlab <- ctx$provider == "gitlab"
  tibble::tibble(
    provider = ctx$provider,
    host = ctx$host,
    project = pick(
      rec,
      if (gitlab) "path_with_namespace" else "full_name",
      .default = NA_character_
    ),
    default_branch = pick(rec, "default_branch", .default = NA_character_),
    visibility = visibility_of(rec, ctx),
    url = pick(
      rec,
      if (gitlab) "web_url" else "html_url",
      .default = NA_character_
    ),
    clone_url = pick(
      rec,
      if (gitlab) "http_url_to_repo" else "clone_url",
      .default = NA_character_
    ),
    raw = list(rec)
  )
}

check_project_name <- function(name, call = rlang::caller_env()) {
  if (
    is.null(name) ||
      !is.character(name) ||
      length(name) != 1 ||
      is.na(name) ||
      !nzchar(trimws(name))
  ) {
    cli::cli_abort(
      c(
        "A project needs a name.",
        "i" = "Try {.code git.project_new(\"analysis-2026\")}."
      ),
      call = call
    )
  }
  invisible(name)
}

check_text <- function(x, what, call = rlang::caller_env()) {
  if (!is.character(x) || length(x) != 1 || is.na(x)) {
    cli::cli_abort("{.arg {what}} must be a single piece of text.", call = call)
  }
  invisible(x)
}

# Add the new project as a remote of the local repository, without touching a
# remote that is already there. Returns the remote's name, or NA.
connect_new_project <- function(root, ctx, clone_url) {
  remotes <- gert::git_remote_list(repo = root)
  name <- if (!"origin" %in% remotes$name) "origin" else ctx$provider
  if (name %in% remotes$name) {
    cli::cli_alert_warning(
      "This repository already has remotes called {.val {remotes$name}}, so the new project was not connected."
    )
    cli::cli_alert_info(
      "Connect it under another name: {.code git.remote_add(\"{clone_url}\", name = \"mirror\")}."
    )
    return(NA_character_)
  }
  gert::git_remote_add(url = clone_url, name = name, repo = root)
  cli::cli_alert_success(
    "Connected this repository to it as remote {.field {name}}."
  )
  if (name != "origin") {
    cli::cli_alert_info(
      "{.field origin} still points where it did. {.code git.remote_use(\"{name}\")} makes CI and merge-request commands use the new one."
    )
  }
  name
}

push_new_project <- function(root, remote_name, host) {
  info <- repo_info(root)
  if (is.na(info$branch)) {
    cli::cli_alert_info(
      "There is nothing to push yet: this repository has no commits."
    )
    return(invisible(FALSE))
  }
  tryCatch(
    git.push(remote = remote_name, repo = root),
    error = function(e) {
      cli::cli_alert_warning(
        "The project was created, but the push did not work: {conditionMessage(e)}"
      )
      cli::cli_alert_info(
        "Pushing needs the token in Git's credential store. Run {.code git.auth(\"{host}\", keep = \"git\")}, then {.code git.push(remote = \"{remote_name}\")}."
      )
      invisible(FALSE)
    }
  )
}
