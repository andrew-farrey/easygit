#' What has changed? Show the state of your repository
#'
#' `git.status()` is the command to run when you are unsure what is going on.
#' It tells you which branch you are on, whether you have commits that are not
#' pushed yet, and which files are changed, staged or new.
#'
#' The result is a [tibble][tibble::tibble] with one row per file, so you can
#' filter it like any other data frame. Printing it gives a friendly summary.
#'
#' @param repo Path to the repository (or any folder inside it). Defaults to the
#'   current working directory.
#'
#' @return A tibble with columns `file`, `status` (`"new"`, `"modified"`,
#'   `"deleted"`, ...) and `staged` (is it queued for the next commit?). Branch,
#'   upstream and ahead/behind counts are stored as attributes and shown when
#'   printed.
#' @family information
#' @export
#' @examples
#' repo <- git.sandbox()
#' writeLines("new analysis", file.path(repo, "analysis.R"))
#' git.status(repo = repo)
#'
#' # It is a tibble, so ordinary data-frame tools work:
#' st <- git.status(repo = repo)
#' st$file
git.status <- function(repo = ".") {
  root <- repo_root(repo)
  st <- tibble::as_tibble(full_status(root))
  st <- st[order(!st$staged, st$file), , drop = FALSE]
  info <- repo_info(root)
  ab <- ahead_behind(root)
  structure(
    st,
    class = c("easygit_status", class(st)),
    repo = root,
    branch = info$branch,
    upstream = info$upstream,
    ahead = ab[["ahead"]],
    behind = ab[["behind"]],
    operation = operation_in_progress(root)
  )
}

#' @export
print.easygit_status <- function(x, ...) {
  root <- attr(x, "repo")
  branch <- attr(x, "branch")
  upstream <- attr(x, "upstream")
  ahead <- attr(x, "ahead")
  behind <- attr(x, "behind")

  cli::cat_line(cli::format_inline("{.strong Repository:} {.path {root}}"))
  operation <- attr(x, "operation")
  if (!is.null(operation) && !is.na(operation)) {
    cli::cat_line(cli::format_inline(
      "{cli::symbol$warning} A {operation} is in progress. Fix any conflicts and run {.code git.continue()} to finish it, or run {.code git.abort()} to cancel it and put everything back as it was."
    ))
  }
  if (is.na(branch)) {
    cli::cat_line(cli::format_inline("{.strong Branch:} (no commits yet)"))
  } else {
    cli::cat_line(cli::format_inline("{.strong Branch:} {.field {branch}}"))
    if (identical(branch, "HEAD") && !is.na(operation)) {
      cli::cat_line(cli::format_inline(
        "{cli::symbol$info} The branch is set aside while the {operation} runs."
      ))
    } else if (is.na(upstream)) {
      cli::cat_line(cli::format_inline(
        "{cli::symbol$info} Local only: this branch has not been pushed. Run {.code git.push()} to publish it."
      ))
    } else if (!is.na(ahead) && ahead > 0 && !is.na(behind) && behind > 0) {
      cli::cat_line(cli::format_inline(
        "{cli::symbol$warning} Diverged from {.field {upstream}}: {ahead} local commit{?s} not pushed, {behind} new on the remote. Run {.code git.push()} or {.code git.pull()} to combine them."
      ))
    } else if (!is.na(ahead) && ahead > 0) {
      cli::cat_line(cli::format_inline(
        "{cli::symbol$arrow_up} {ahead} local commit{?s} not pushed to {.field {upstream}} yet. Run {.code git.push()}."
      ))
    } else if (!is.na(behind) && behind > 0) {
      cli::cat_line(cli::format_inline(
        "{cli::symbol$arrow_down} {behind} new commit{?s} on {.field {upstream}}. Run {.code git.pull()}."
      ))
    } else {
      cli::cat_line(cli::format_inline(
        "{cli::symbol$tick} Up to date with {.field {upstream}}."
      ))
    }
  }
  cli::cat_line()

  if (nrow(x) == 0) {
    cli::cat_line(cli::format_inline(
      "{cli::symbol$tick} Nothing to commit. Your working folder is clean."
    ))
    return(invisible(x))
  }

  print_group <- function(rows, title, colour) {
    if (nrow(rows) == 0) {
      return(invisible())
    }
    cli::cat_line(cli::style_bold(title))
    for (i in seq_len(nrow(rows))) {
      cli::cat_line(
        "  ",
        colour(format(rows$status[i], width = 9)),
        " ",
        rows$file[i]
      )
    }
    cli::cat_line()
  }
  print_group(x[x$staged, ], "Ready to commit (staged):", cli::col_green)
  print_group(
    x[!x$staged & x$status != "new", ],
    "Changed, not staged:",
    cli::col_yellow
  )
  print_group(
    x[!x$staged & x$status == "new", ],
    "New files (not tracked yet):",
    cli::col_red
  )

  if (!is.null(operation) && !is.na(operation)) {
    cli::cat_line(cli::format_inline(
      "Next: fix each conflicted file, mark it as fixed with {.code git.stage()} (or {.code git.add()}), then run {.code git.continue()} to finish"
    ))
  } else {
    cli::cat_line(cli::format_inline(
      "Next: {.code git.commit(\"describe what you did\")}"
    ))
  }
  invisible(x)
}
