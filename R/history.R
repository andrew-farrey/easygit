#' Browse the commit history
#'
#' `git.history()` lists recent commits, newest first, and marks the ones that
#' exist only on your computer so you always know what has and has not been
#' shared.
#'
#' @param n How many commits to show. Defaults to 20.
#' @param file Optional file; show only commits that touched it.
#' @param branch Branch (or commit) to read history from. Defaults to the
#'   branch you are on.
#' @param repo Path to the repository.
#'
#' @return A tibble with columns `commit` (short id), `author`, `time`,
#'   `message` (first line), `merge`, `files` (how many files changed),
#'   `pushed` (`TRUE`/`FALSE`, or `NA` when there is no remote branch to
#'   compare with) and `id` (the full commit hash).
#' @family information
#' @export
#' @examples
#' repo <- git.sandbox()
#' git.history(repo = repo)
#'
#' h <- git.history(n = 5, repo = repo)
#' h$message
git.history <- function(n = 20, file = NULL, branch = "HEAD", repo = ".") {
  root <- repo_root(repo)
  empty <- tibble::tibble(
    commit = character(),
    author = character(),
    time = as.POSIXct(character()),
    message = character(),
    merge = logical(),
    files = integer(),
    pushed = logical(),
    id = character()
  )
  if (is.na(repo_info(root)$commit)) {
    cli::cli_alert_info(
      "No commits yet. Make your first with {.code git.commit(\"First commit\")}."
    )
    return(structure(empty, class = c("easygit_history", class(empty))))
  }

  if (!is.null(file)) {
    file <- rel_to_root(file, root)
  }
  log <- tryCatch(
    gert::git_log(ref = branch, max = n, path = file, repo = root),
    error = function(e) explain_error(e, "read the history")
  )

  pushed <- rep(NA, nrow(log))
  info <- repo_info(root)
  if (identical(branch, "HEAD") && !is.na(info$upstream_ref)) {
    pushed <- reachable_from(root, log$commit, info$upstream_ref)
  }

  out <- tibble::tibble(
    commit = short_id(log$commit),
    author = sub(" <.*$", "", log$author),
    time = log$time,
    message = first_line(log$message),
    merge = log$merge,
    files = as.integer(log$files),
    pushed = pushed,
    id = log$commit
  )
  structure(out, class = c("easygit_history", class(out)))
}

# For each commit id: is it part of `ref`'s history? Asked of the commit graph
# one commit at a time, so it does not matter how far back the commit is or
# whether the log was filtered to one file. `NA` means "could not tell".
reachable_from <- function(root, ids, ref) {
  tip <- tryCatch(
    gert::git_commit_id(ref, repo = root),
    error = function(e) NA_character_
  )
  vapply(
    ids,
    \(id) {
      if (is.na(tip)) {
        return(NA)
      }
      if (identical(id, tip)) {
        return(TRUE)
      }
      tryCatch(
        isTRUE(gert::git_commit_descendant_of(
          ancestor = id,
          ref = tip,
          repo = root
        )),
        error = function(e) NA
      )
    },
    logical(1),
    USE.NAMES = FALSE
  )
}

#' @export
print.easygit_history <- function(x, ...) {
  if (nrow(x) == 0) {
    return(invisible(x))
  }
  ago <- fmt_ago(x$time)
  for (i in seq_len(nrow(x))) {
    tag <- if (isFALSE(x$pushed[i])) cli::col_yellow("  [local only]") else ""
    cli::cat_line(
      cli::col_yellow(x$commit[i]),
      "  ",
      cli::col_silver(format(ago[i], width = 12)),
      "  ",
      format(x$author[i], width = 16),
      "  ",
      x$message[i],
      tag
    )
  }
  if (any(!x$pushed, na.rm = TRUE)) {
    cli::cat_line()
    cli::cat_line(cli::format_inline(
      "{cli::symbol$info} Commits marked {.emph local only} are saved on your computer. Run {.code git.push()} to share them."
    ))
  }
  invisible(x)
}
