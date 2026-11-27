#' Branches on the server
#'
#' Local branches are your own; the *server's* copies are shared. These
#' commands change the server's.
#'
#' * `git.branch_delete_remote()` deletes a branch from GitHub or GitLab, for
#'   example after its merge request is merged. Your local copy is untouched.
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
    gert::git_remote_ls(remote = target, repo = root)$ref,
    error = function(e) explain_error(e, "look at the server's branches")
  )
  if (!paste0("refs/heads/", name) %in% on_server) {
    cli::cli_abort(c(
      "{.field {target}} has no branch called {.field {name}}.",
      "i" = "It may already be gone: {.code git.fetch()} refreshes your view."
    ))
  }
  ctx <- tryCatch(provider_context(root, target), error = function(e) NULL)
  if (!is.null(ctx) && identical(server_default_branch(ctx), name)) {
    cli::cli_abort(c(
      "{.field {name}} is the project's default branch, so it cannot be deleted.",
      "i" = "Make another branch the default first: {.code git.project_default_branch(\"other\")}."
    ))
  }
  confirm_action(
    what = paste0(
      "delete the branch ",
      name,
      " from ",
      target,
      " for everyone. Any open merge or pull request from it will be closed. Your own copy is untouched"
    ),
    confirm = confirm
  )
  ok <- delete_server_branch(root, target, name)
  invisible(ok)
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

# Publish `new`, move the project's default branch if it was `old`, and delete
# `old` on the server, reporting each step.
rename_on_server <- function(root, target, old, new) {
  tryCatch(
    gert::git_push(
      remote = target,
      refspec = paste0("refs/heads/", new, ":refs/heads/", new),
      set_upstream = TRUE,
      verbose = FALSE,
      repo = root
    ),
    error = function(e) explain_error(e, "publish the renamed branch")
  )
  cli::cli_alert_success("Published {.field {new}} to {.field {target}}.")

  on_server <- tryCatch(
    paste0("refs/heads/", old) %in%
      gert::git_remote_ls(remote = target, repo = root)$ref,
    error = function(e) FALSE
  )
  if (!on_server) {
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
  delete_server_branch(root, target, old)
  invisible(TRUE)
}

delete_server_branch <- function(root, target, name) {
  tryCatch(
    {
      gert::git_push(
        remote = target,
        refspec = paste0(":refs/heads/", name),
        verbose = FALSE,
        repo = root
      )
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
