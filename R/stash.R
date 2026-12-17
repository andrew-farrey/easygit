#' Set work aside temporarily: stash
#'
#' A *stash* is a shelf for unfinished work. `git.stash()` takes the edits you
#' have made since your last commit, saves them on the shelf, and puts your
#' files back the way they were at that commit. The edits are **not deleted**.
#' They stay on the shelf until you ask for them back, which makes this the safe
#' way to clear your folder before `git.pull()` or before switching branches.
#' (`git.pull(stash = TRUE)` does the shelving, pulling and restoring for you.)
#'
#' The four functions work like this:
#'
#' * `git.stash()` puts your current edits on the shelf.
#' * `git.stash_list()` shows what is on the shelf. Each stash has a number
#'   (`index`, with `0` the newest) and the label you gave it.
#' * `git.stash_pop()` takes a stash off the shelf and puts its edits back into
#'   your files. ("Pop" is Git's word for take it off the shelf and use it.)
#'   Once the edits are back, that stash is gone from the shelf.
#' * `git.stash_drop()` throws a stash away **without** restoring it. Those
#'   edits are lost for good, so easygit asks first.
#'
#' If you just want your edits to disappear and have no plan to use them again,
#' use [git.discard()] instead. It **permanently throws away** your unsaved
#' edits and puts your files back the way they were at your last commit.
#' Nothing is kept and nothing can bring them back, so easygit shows what
#' will be lost and asks first. A stash is for edits you want to keep.
#'
#' @param message Optional label to remember what is on the shelf.
#' @param untracked Also stash brand-new files that Git is not tracking yet.
#' @param index Which stash to use, as numbered by `git.stash_list()`. `0` is
#'   the newest one.
#' @param confirm Set to `FALSE` to skip confirmation questions (scripts).
#' @param repo Path to the repository.
#'
#' @return `git.stash_list()` returns a tibble of stashes. The others return
#'   invisibly (`TRUE` when something happened).
#' @seealso [git.glossary()] for the meaning of other Git words.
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
  cli::cli_alert_info(
    "Your edits are saved, not deleted. Bring them back with {.code git.stash_pop()}, or see the shelf with {.code git.stash_list()}."
  )
  invisible(TRUE)
}

#' @rdname git.stash
#' @export
git.stash_list <- function(repo = ".") {
  root <- repo_root(repo)
  out <- tibble::as_tibble(gert::git_stash_list(repo = root))
  if (nrow(out) == 0) {
    cli::cli_alert_info("The stash shelf is empty.")
  } else {
    cli::cli_alert_info(
      "{nrow(out)} stash{?es} on the shelf. {.field index} 0 is the newest. Put one back into your files with {.code git.stash_pop(index = 0)}, or throw one away for good with {.code git.stash_drop(index = 0)}."
    )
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
  cli::cli_alert_info(
    "The edits are in your files again, and that stash is no longer on the shelf."
  )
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
  cli::cli_alert_success(
    "Dropped the stash. Those shelved edits are gone for good."
  )
  invisible(TRUE)
}
