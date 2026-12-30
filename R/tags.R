#' Tags: name a moment in your history
#'
#' A *tag* is a permanent, human-friendly name for one commit, such as
#' `"v1.0.3"` or `"submitted-to-journal"`. Unlike a branch it never moves.
#' Tags are how you mark releases, submissions and "the version that produced
#' the paper".
#'
#' * `git.tag()` lists them, newest first.
#' * `git.tag_new()` creates one on the current commit (or any commit).
#' * `git.tag_delete()` removes one.
#'
#' Tags are only on your computer until you share them: `git.tag_new(push =
#' TRUE)` does both in one step. GitHub and GitLab both show tags (and the
#' releases built on them) on the project's page.
#'
#' @param name The tag's name, for example `"v1.0.0"`. No spaces.
#' @param message A note describing the tag. Defaults to the name.
#' @param ref The commit to tag: an id from [git.history()], a branch name, or
#'   `"HEAD"` (the default, your latest commit).
#' @param push Also send the tag to the remote.
#' @param remote Remote to push to, or to delete from. `NULL` uses the branch's
#'   own remote (usually `"origin"`).
#' @param delete_remote Also delete the tag on the remote.
#' @param confirm Set to `FALSE` to skip the confirmation question (scripts).
#' @param repo Path to the repository.
#'
#' @return `git.tag()` returns a tibble with `name`, `commit` and `message`.
#'   `git.tag_new()` and `git.tag_delete()` invisibly return the tag name.
#' @family saving work
#' @export
#' @examples
#' repo <- git.sandbox()
#' git.tag_new("v0.1.0", "First draft", repo = repo)
#' git.tag(repo = repo)
git.tag <- function(repo = ".") {
  root <- repo_root(repo)
  tags <- tibble::as_tibble(gert::git_tag_list(repo = root))
  msg <- vapply(
    tags$commit,
    function(id) {
      tryCatch(
        first_line(gert::git_commit_info(id, repo = root)$message),
        error = function(e) NA_character_
      )
    },
    character(1),
    USE.NAMES = FALSE
  )
  out <- tibble::tibble(
    name = tags$name,
    commit = tags$commit,
    message = msg
  )
  # Newest commit first; tags on commits made in the same second go by version
  # number, so v0.10.0 comes before v0.9.0
  made <- vapply(
    tags$commit,
    \(id) {
      tryCatch(
        as.numeric(gert::git_commit_info(id, repo = root)$time),
        error = \(e) NA_real_
      )
    },
    numeric(1),
    USE.NAMES = FALSE
  )
  version <- numeric_version(sub("^[^0-9]*", "", tags$name), strict = FALSE)
  out <- out[order(made, xtfrm(version), tags$name, decreasing = TRUE), ]
  structure(out, class = c("easygit_tags", class(out)))
}

#' @export
print.easygit_tags <- function(x, ...) {
  if (nrow(x) == 0) {
    cli::cat_line("No tags yet. Make one with git.tag_new(\"v0.1.0\").")
    return(invisible(x))
  }
  for (i in seq_len(nrow(x))) {
    cli::cat_line(
      format(x$name[i], width = max(nchar(x$name), 8L)),
      " ",
      cli::col_silver(short_id(x$commit[i])),
      " ",
      x$message[i]
    )
  }
  invisible(x)
}

#' @rdname git.tag
#' @export
git.tag_new <- function(
  name,
  message = NULL,
  ref = "HEAD",
  push = FALSE,
  remote = NULL,
  repo = "."
) {
  root <- repo_root(repo)
  if (
    missing(name) ||
      !is.character(name) ||
      length(name) != 1 ||
      !nzchar(name) ||
      grepl("[[:space:]]", name)
  ) {
    cli::cli_abort(c(
      "A tag needs a name without spaces.",
      "i" = "Try {.code git.tag_new(\"v1.0.0\")}."
    ))
  }
  if (name %in% gert::git_tag_list(repo = root)$name) {
    cli::cli_abort(c(
      "A tag called {.val {name}} already exists.",
      "i" = "Tags never move. Pick a new name, or remove the old one with {.code git.tag_delete(\"{name}\")}."
    ))
  }
  id <- tryCatch(
    gert::git_commit_id(ref, repo = root),
    error = function(e) {
      cli::cli_abort(c(
        "{.val {ref}} is not a commit easygit can find.",
        "i" = "Copy an id from {.code git.history()}."
      ))
    }
  )
  check_identity(root)
  tryCatch(
    gert::git_tag_create(name, message %||% name, ref = id, repo = root),
    error = function(e) explain_error(e, "create the tag")
  )
  cli::cli_alert_success(
    "Tagged {.code {short_id(id)}} as {.field {name}} on your computer."
  )
  if (isTRUE(push)) {
    target <- remote %||%
      default_remote(repo_info(root), gert::git_remote_list(repo = root))
    tryCatch(
      gert_push(
        remote = target,
        refspec = paste0("refs/tags/", name),
        verbose = FALSE,
        repo = root
      ),
      error = function(e) explain_error(e, "push the tag")
    )
    cli::cli_alert_success("Pushed tag {.field {name}} to {.field {target}}.")
  } else {
    cli::cli_alert_info(
      "It is not on the remote yet. Share it with {.code git.tag_new(..., push = TRUE)} next time, or {.code gert::git_tag_push(\"{name}\")}."
    )
  }
  invisible(name)
}

#' @rdname git.tag
#' @export
git.tag_delete <- function(
  name,
  delete_remote = FALSE,
  remote = NULL,
  confirm = TRUE,
  repo = "."
) {
  root <- repo_root(repo)
  if (
    !is.character(name) ||
      length(name) != 1 ||
      !name %in% gert::git_tag_list(repo = root)$name
  ) {
    cli::cli_abort(c(
      "There is no tag called {.val {name}}.",
      "i" = "List them with {.code git.tag()}."
    ))
  }
  confirm_action(
    what = paste0(
      "delete the tag ",
      name,
      if (delete_remote) {
        " here and on the remote (anyone using it will lose it)"
      }
    ),
    confirm = confirm
  )
  gert::git_tag_delete(name, repo = root)
  cli::cli_alert_success("Deleted tag {.field {name}} from your computer.")
  if (isTRUE(delete_remote)) {
    target <- remote %||%
      default_remote(repo_info(root), gert::git_remote_list(repo = root))
    tryCatch(
      gert_push(
        remote = target,
        refspec = paste0(":refs/tags/", name),
        verbose = FALSE,
        repo = root
      ),
      error = function(e) explain_error(e, "delete the tag on the remote")
    )
    cli::cli_alert_success(
      "Deleted tag {.field {name}} from {.field {target}}."
    )
  }
  invisible(name)
}
