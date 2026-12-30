#' See exactly what changed in your files
#'
#' `git.diff()` shows line-by-line changes. By default it compares your files
#' with the last commit, so it covers everything you would lose if you
#' discarded your work.
#'
#' @param file Optional file(s) to limit the comparison to.
#' @param from,to Compare two points in history instead: `git.diff(from =
#'   "HEAD~3")` shows what changed since three commits ago, and `git.diff(from
#'   = "v1.0", to = "v2.0")` what changed between two tags. Each can be a
#'   commit id, a branch or tag name, or `"HEAD~n"`. Leave `to` out to compare
#'   with your working folder. `what` is ignored when `from` is given.
#' @param what Which changes to show: `"all"` (everything since the last
#'   commit, the default), `"unstaged"` (not yet staged), or `"staged"` (queued
#'   for the next commit).
#' @param repo Path to the repository.
#'
#' @return A tibble with one row per changed file and columns `file`,
#'   `additions` and `deletions`. The full patch text is attached as the
#'   `patch` attribute and shown (with color) when the result is printed.
#'   New files that Git is not tracking yet do not appear in diffs; use
#'   [git.status()] to see them.
#' @family information
#' @export
#' @examples
#' repo <- git.sandbox()
#' writeLines(c("first line", "second line"), file.path(repo, "README.md"))
#' git.diff(repo = repo)
#'
#' # The tibble is handy for summaries
#' d <- git.diff(repo = repo)
#' sum(d$additions)
git.diff <- function(
  file = NULL,
  what = c("all", "unstaged", "staged"),
  from = NULL,
  to = NULL,
  repo = "."
) {
  what <- rlang::arg_match(what)
  root <- repo_root(repo)
  if (length(file)) {
    file <- rel_to_root(file, root)
  }
  if (!is.null(from)) {
    return(diff_between(root, file, from, to))
  }

  head_exists <- !is.na(repo_info(root)$commit)
  base <- switch(
    what,
    all = if (head_exists) "HEAD" else NULL,
    unstaged = NULL,
    staged = "--cached"
  )
  paths <- if (length(file)) c("--", file) else character()
  args_for <- function(mode) c("diff", "--no-color", mode, base, paths)

  patch <- git_cli(args_for(character()), root)$stdout
  numstat <- git_cli(args_for("--numstat"), root)$stdout

  rows <- strsplit(trimws(numstat), "\n", fixed = TRUE)[[1]]
  rows <- rows[nzchar(rows)]
  parts <- strsplit(rows, "\t", fixed = TRUE)
  num <- function(v) suppressWarnings(as.integer(v))
  out <- tibble::tibble(
    file = vapply(parts, function(p) p[3], character(1)),
    additions = vapply(parts, function(p) num(p[1]), integer(1)),
    deletions = vapply(parts, function(p) num(p[2]), integer(1))
  )
  structure(
    out,
    class = c("easygit_diff", class(out)),
    patch = patch,
    what = what
  )
}

#' @export
print.easygit_diff <- function(x, ...) {
  patch <- attr(x, "patch")
  if (nrow(x) == 0) {
    cli::cat_line(cli::format_inline(
      "{cli::symbol$tick} No differences ({attr(x, 'what')})."
    ))
    return(invisible(x))
  }
  n <- nrow(x)
  adds <- sum(x$additions, na.rm = TRUE)
  dels <- sum(x$deletions, na.rm = TRUE)
  cli::cat_line(cli::format_inline(
    "{.strong {n} file{?s} changed}: {cli::col_green(paste0('+', adds))} {cli::col_red(paste0('-', dels))}"
  ))
  cli::cat_line()
  lines <- strsplit(patch, "\n", fixed = TRUE)[[1]]
  coloured <- vapply(
    lines,
    function(l) {
      if (
        startsWith(l, "+++") ||
          startsWith(l, "---") ||
          startsWith(l, "diff --git")
      ) {
        cli::style_bold(l)
      } else if (startsWith(l, "@@")) {
        cli::col_cyan(l)
      } else if (startsWith(l, "+")) {
        cli::col_green(l)
      } else if (startsWith(l, "-")) {
        cli::col_red(l)
      } else {
        l
      }
    },
    character(1),
    USE.NAMES = FALSE
  )
  cli::cat_line(coloured)
  invisible(x)
}

# Differences between two commits (or one commit and the working folder).
diff_between <- function(root, file, from, to) {
  refs <- c(from, to)
  for (r in refs) {
    ok <- tryCatch(gert::git_commit_id(r, repo = root), error = function(e) {
      NULL
    })
    if (is.null(ok)) {
      cli::cli_abort(c(
        "{.val {r}} is not a commit easygit can find.",
        "i" = "Use an id from {.code git.history()}, a branch or tag name, or {.val HEAD~2}, which means two commits before the one you are on."
      ))
    }
  }
  paths <- if (length(file)) c("--", file) else character()
  patch <- git_cli(c("diff", "--no-color", refs, paths), root)$stdout
  numstat <- git_cli(c("diff", "--numstat", refs, paths), root)$stdout
  rows <- strsplit(trimws(numstat), "\n", fixed = TRUE)[[1]]
  rows <- rows[nzchar(rows)]
  parts <- strsplit(rows, "\t", fixed = TRUE)
  num <- function(v) suppressWarnings(as.integer(v))
  out <- tibble::tibble(
    file = vapply(parts, function(p) p[3], character(1)),
    additions = vapply(parts, function(p) num(p[1]), integer(1)),
    deletions = vapply(parts, function(p) num(p[2]), integer(1))
  )
  structure(
    out,
    class = c("easygit_diff", class(out)),
    patch = patch,
    what = paste0(
      from,
      if (!is.null(to)) paste0(" to ", to) else " to your working folder"
    )
  )
}
