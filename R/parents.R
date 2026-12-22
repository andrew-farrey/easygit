#' Inspect a commit's parents and compare their changes
#'
#' Each row shows what changed **from that parent to the selected commit**.
#' Use the row's parent number as the baseline for [git.cherry_pick()].
#'
#' @param commit One commit ID, tag, branch or revision. Defaults to `"HEAD"`.
#' @param repo Path inside the local repository.
#'
#' @details
#' Git records parents in order. For a typical merge, parent 1 was the tip
#' of the checked-out branch and parent 2 was the tip being merged into it.
#' The numbers describe the original merge, regardless of your current branch.
#' Inspect the subjects and changes before choosing a baseline.
#'
#' Counts compare each parent's tree with the final tree, including manual
#' conflict resolutions. Binary files count toward files changed but do
#' not contribute line counts. Git detects renames. Counts describe the
#' source patch, which may apply differently on another branch.
#'
#' @return Invisibly, a tibble in Git's parent order. `parent` is the
#'   one-based integer position, `commit` is the full parent ID and
#'   `subject` is its first message line. `files_changed`, `additions` and
#'   `deletions` are integer counts. An initial commit has zero rows, an
#'   ordinary commit has one and a merge has two or more.
#' @seealso [git.history()], [git.cherry_pick()]
#' @export
#' @examples
#' if (nzchar(Sys.which("git"))) {
#'   repo <- git.sandbox()
#'   git.branch_new("fix", repo = repo)
#'   writeLines("units <- 'per person'", file.path(repo, "units.R"))
#'   git.commit("Label units", repo = repo)
#'   git.switch("main", repo = repo)
#'   git.merge("fix", ff = "never", repo = repo)
#'   parents <- git.parents(repo = repo)
#'   parents$commit
#' }
git.parents <- function(commit = "HEAD", repo = ".") {
  root <- repo_root(repo)
  id <- cherry_revision(commit, root)
  info <- git_cli(c("show", "-s", "--no-notes", "--format=%h %s%n%P", id), root)
  lines <- strsplit(info$stdout, "\n", fixed = TRUE)[[1]]
  cli::cli_h2("Parents of {lines[[1]]}")
  ids <- strsplit(lines[[2]], " ", fixed = TRUE)[[1]]
  rows <- lapply(ids, \(base) {
    subject <- git_cli(c("show", "-s", "--no-notes", "--format=%s", base), root)
    diff <- git_cli(
      c("diff", "--numstat", "--find-renames", base, id, "--"),
      root
    )
    files <- strsplit(diff$stdout, "\n", fixed = TRUE)[[1]]
    fields <- strsplit(files, "\t", fixed = TRUE)
    counts <- function(column) {
      values <- vapply(fields, `[[`, character(1), column)
      sum(as.integer(values[values != "-"]))
    }
    list(
      subject = trimws(subject$stdout),
      files = length(files),
      added = counts(1L),
      removed = counts(2L)
    )
  })
  parents <- tibble::tibble(
    parent = seq_along(ids),
    commit = ids,
    subject = vapply(rows, `[[`, character(1), "subject"),
    files_changed = vapply(rows, `[[`, integer(1), "files"),
    additions = vapply(rows, `[[`, integer(1), "added"),
    deletions = vapply(rows, `[[`, integer(1), "removed")
  )
  if (nrow(parents)) {
    cli::cli_text("Changes from each parent to {short_id(id)}")
    cli::cat_line(sprintf(
      "%d. %s  %s  (files changed: %d, +%d -%d)",
      parents$parent,
      short_id(ids),
      parents$subject,
      parents$files_changed,
      parents$additions,
      parents$deletions
    ))
  } else {
    cli::cli_alert_info("This commit has no parents in the available history.")
  }
  invisible(parents)
}
