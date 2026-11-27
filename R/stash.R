#' Set work aside temporarily: stash
#'
#' A *stash* is a shelf for unfinished work. `git.stash()` puts your
#' uncommitted changes on the shelf and gives you a clean folder, which is
#' handy before pulling or switching branches. `git.stash_pop()` puts the
#' latest stash back.
#'
#' @param message Optional label to remember what is on the shelf.
#' @param untracked Also stash brand-new files that Git is not tracking yet.
#' @param index Which stash to use. `0` is the most recent one.
#' @param confirm Set to `FALSE` to skip confirmation questions (scripts).
#' @param repo Path to the repository.
#'
#' @return `git.stash_list()` returns a tibble of stashes. The others return
#'   invisibly (`TRUE` when something happened).
#' @family saving work
#' @export
#' @examples
#' repo <- git.sandbox()
#' writeLines("unfinished", file.path(repo, "README.md"))
#' git.stash("half-done edit", repo = repo)
#' git.stash_list(repo = repo)
#' git.stash_pop(repo = repo)
git.stash <- function(message = "", untracked = FALSE, repo = ".") {
  root <- repo_root(repo)
  if (is.na(repo_info(root)$commit)) {
    cli::cli_abort("You can't stash before the first commit.")
  }
  st <- gert::git_status(repo = root)
  stashable <- if (untracked) nrow(st) > 0 else any(st$status != "new")
  if (!stashable) {
    cli::cli_alert_info("Nothing to stash. Your working folder is clean.")
    return(invisible(FALSE))
  }
  check_identity(root)
  tryCatch(
    gert::git_stash_save(
      message = message,
      include_untracked = untracked,
      repo = root
    ),
    error = function(e) explain_error(e, "stash your changes")
  )
  cli::cli_alert_success(
    "Shelved your changes. Your folder now matches the last commit."
  )
  cli::cli_alert_info("Bring them back with {.code git.stash_pop()}.")
  invisible(TRUE)
}

#' @rdname git.stash
#' @export
git.stash_list <- function(repo = ".") {
  root <- repo_root(repo)
  out <- tibble::as_tibble(gert::git_stash_list(repo = root))
  if (nrow(out) == 0) {
    cli::cli_alert_info("The stash shelf is empty.")
  }
  out
}

#' @rdname git.stash
#' @export
git.stash_pop <- function(index = 0, repo = ".") {
  root <- repo_root(repo)
  if (nrow(gert::git_stash_list(repo = root)) == 0) {
    cli::cli_alert_info("The stash shelf is empty. Nothing to bring back.")
    return(invisible(FALSE))
  }
  tryCatch(
    gert::git_stash_pop(index = index, repo = root),
    error = function(e) explain_error(e, "restore the stash")
  )
  cli::cli_alert_success("Brought your stashed changes back.")
  invisible(TRUE)
}

#' @rdname git.stash
#' @export
git.stash_drop <- function(index = 0, confirm = TRUE, repo = ".") {
  root <- repo_root(repo)
  stashes <- gert::git_stash_list(repo = root)
  if (nrow(stashes) == 0) {
    cli::cli_alert_info("The stash shelf is empty.")
    return(invisible(FALSE))
  }
  confirm_action(
    what = "permanently delete a stash (the shelved changes are lost)",
    details = stashes$message[stashes$index == index],
    confirm = confirm
  )
  gert::git_stash_drop(index = index, repo = root)
  cli::cli_alert_success("Dropped the stash.")
  invisible(TRUE)
}
