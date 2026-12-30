#' Fix up your last commit, or fetch an old version of a file
#'
#' * `git.amend()` folds new edits (and/or a new message) into your most recent
#'   commit instead of making another one. It is the tidy way to keep working
#'   on one logical change: commit a small first version, then amend it as you
#'   go ("the repeated amend").
#' * `git.restore()` brings back a file as it was in an earlier commit, which
#'   is how you look at, or recover, the past. Your history is not changed: the
#'   old version simply arrives in your working folder as an edit, ready to
#'   review and commit (or discard).
#'
#' Amending *rewrites* a commit, so `git.amend()` refuses once the commit is on
#' the remote: others may already have it. Use a normal commit, or
#' [git.revert()], for pushed work. Because an amended commit has a new id, an
#' amend can always be taken back with [git.undo()].
#'
#' @param message A new commit message. `NULL` keeps the old one.
#' @param files,all,allow_risky As in [git.commit()]: which edits to fold in.
#'   With neither given, all changed files are included, except secrets. The
#'   edits you fold in get the same secret scan as a new commit, and
#'   `allow_risky = TRUE` turns it off.
#' @param file The file to restore, relative to the repository. A folder or a
#'   pattern such as `"R/*.R"` restores every tracked file it covers. Whenever
#'   that would overwrite uncommitted edits, easygit lists the files and asks
#'   first, because those edits cannot be brought back.
#' @param from Where to take it from: a commit id from [git.history()], a branch
#'   or tag name, or `"HEAD~2"` (two commits ago). The default, `"HEAD"`, is
#'   your latest commit, which makes `git.restore("file")` undo uncommitted
#'   edits to that one file.
#' @param confirm Set to `FALSE` to skip the confirmation question (scripts).
#' @param repo Path to the repository.
#'
#' @return `git.amend()` invisibly returns the new commit's id; `git.restore()`
#'   invisibly returns the file name.
#' @family saving work
#' @export
#' @examples
#' repo <- git.sandbox()
#' writeLines("x <- 1", file.path(repo, "analysis.R"))
#' git.commit("Start analysis", repo = repo)
#' writeLines("x <- 2", file.path(repo, "analysis.R"))
#' git.amend(confirm = FALSE, repo = repo) # same commit, newer contents
#'
#' # What did analysis.R look like one commit ago?
#' git.restore("analysis.R", from = "HEAD~1", confirm = FALSE, repo = repo)
git.amend <- function(
  message = NULL,
  files = NULL,
  all = FALSE,
  allow_risky = FALSE,
  confirm = TRUE,
  repo = "."
) {
  root <- repo_root(repo)
  info <- repo_info(root)
  if (is.na(info$commit)) {
    cli::cli_abort("There is no commit to amend yet.")
  }
  if (
    !is.null(message) &&
      (!is.character(message) ||
        length(message) != 1 ||
        !nzchar(trimws(message)))
  ) {
    cli::cli_abort("{.arg message} must be a short description in quotes.")
  }
  check_nothing_in_progress(root)
  if (is_pushed(root, info, info$commit)) {
    cli::cli_abort(c(
      "That commit is already on the remote ({.field {info$upstream}}), so amending it would rewrite shared history.",
      "i" = "Make a new commit with {.code git.commit()}, or cancel the old one out with {.code git.revert()}."
    ))
  }
  # A branch you never pushed can still start on commits that others have
  if (on_any_remote(root, info$commit)) {
    cli::cli_abort(c(
      "That commit is already on the remote (on another branch), so amending it would rewrite shared history.",
      "i" = "Make a new commit with {.code git.commit()}."
    ))
  }
  check_identity(root)
  staged_now <- staged_status(root)
  newly <- character()
  if (is.null(files) && !all && nrow(staged_now) > 0) {
    # keep to what was staged by hand, as git.commit() does
  } else {
    newly <- stage_files(root, files, allow_risky = allow_risky)
  }
  staged <- staged_status(root)
  if (nrow(staged) == 0 && is.null(message)) {
    cli::cli_alert_info("Nothing to amend: no new edits and no new message.")
    return(invisible(NULL))
  }
  check_secrets(
    root,
    allow_risky,
    unstage = setdiff(newly, staged_now$file),
    what = "amended"
  )
  old <- first_line(gert::git_commit_info("HEAD", repo = root)$message)
  confirm_action(
    what = paste0(
      "replace your last commit (",
      short_id(info$commit),
      " \"",
      old,
      "\") with a new version",
      if (nrow(staged)) {
        paste0(
          " that also includes ",
          nrow(staged),
          " changed file",
          if (nrow(staged) != 1) "s"
        )
      },
      ". It gets a new id; the old one is not shared yet"
    ),
    details = staged$file,
    confirm = confirm
  )
  args <- c(
    "commit",
    "--amend",
    if (is.null(message)) "--no-edit" else c("-m", message)
  )
  git_cli(args, root)
  id <- gert::git_commit_id("HEAD", repo = root)
  cli::cli_alert_success(
    "Amended. The commit is now {.code {short_id(id)}}: {first_line(message %||% old)}"
  )
  cli::cli_alert_info(
    "Saved on your computer only. Run {.code git.push()} to share it, or {.code git.undo()} to move your branch back to where it was before."
  )
  invisible(id)
}

#' @rdname git.amend
#' @export
git.restore <- function(file, from = "HEAD", confirm = TRUE, repo = ".") {
  root <- repo_root(repo)
  if (
    missing(file) ||
      !is.character(file) ||
      length(file) < 1 ||
      !all(nzchar(file))
  ) {
    cli::cli_abort(c(
      "Say which file to restore.",
      "i" = "For example {.code git.restore(\"analysis.R\", from = \"HEAD~2\")}, where {.code HEAD~2} means two commits before the one you are on. {.code git.glossary(\"HEAD\")} explains more."
    ))
  }
  id <- tryCatch(
    gert::git_commit_id(from, repo = root),
    error = function(e) {
      cli::cli_abort(c(
        "{.val {from}} is not a commit easygit can find.",
        "i" = "Copy an id from {.code git.history()}, or try {.val HEAD~1}, which means one commit before the one you are on."
      ))
    }
  )
  rel <- rel_to_root(file, root)
  # A folder or a pattern such as "*.R" can cover many files, so ask Git which
  # files under the paths have edits that the restore would overwrite.
  touched <- unsaved_edits_under(root, rel)
  info <- gert::git_commit_info(id, repo = root)
  confirm_action(
    what = paste0(
      "replace ",
      paste(rel, collapse = ", "),
      " with the version from ",
      short_id(id),
      " (\"",
      first_line(info$message),
      "\")",
      if (length(touched)) {
        paste0(
          ", discarding your uncommitted edits to ",
          length(touched),
          if (length(touched) == 1) " file" else " files",
          ". Those edits cannot be brought back"
        )
      }
    ),
    details = touched,
    level = 1L,
    confirm = if (length(touched)) confirm else FALSE
  )
  res <- git_cli(
    c("restore", paste0("--source=", id), "--worktree", "--", rel),
    root,
    ok_fail = TRUE
  )
  if (res$status != 0) {
    cli::cli_abort(c(
      "{.file {rel}} did not exist in {.code {short_id(id)}}, or could not be restored.",
      "x" = trimws(res$stderr),
      "i" = "See which files that commit had with {.code git.history(file = \"{rel[1]}\")}."
    ))
  }
  cli::cli_alert_success(
    "Restored {.file {rel}} from {.code {short_id(id)}}. It shows as an edit now: review it with {.code git.diff()}, keep it with {.code git.commit()}."
  )
  invisible(rel)
}

# Tracked files under `paths` (files, folders or patterns) whose working copy
# differs from what is staged: the edits `git restore --worktree` would destroy.
unsaved_edits_under <- function(root, paths, call = rlang::caller_env()) {
  res <- git_cli(
    c("diff", "--name-only", "--", paths),
    root,
    ok_fail = TRUE,
    call = call
  )
  if (res$status != 0) {
    cli::cli_abort(
      c(
        "easygit could not check {.file {paths}} for uncommitted edits, so nothing was restored.",
        "x" = trimws(res$stderr)
      ),
      call = call
    )
  }
  # Git quotes only unusual names (with tabs or quotes, say); any name at all
  # is enough to ask, so the quoting does not matter here.
  out <- strsplit(res$stdout, "\n", fixed = TRUE)[[1]]
  out[nzchar(out)]
}

check_nothing_in_progress <- function(root, call = rlang::caller_env()) {
  op <- operation_in_progress(root)
  if (!is.na(op)) {
    cli::cli_abort(
      c(
        "A {op} is in progress.",
        "i" = "Finish it with {.code git.continue()} or back out with {.code git.abort()} first."
      ),
      call = call
    )
  }
  invisible(TRUE)
}

# Is `id` part of any remote branch we know about?
on_any_remote <- function(root, id) {
  branches <- gert::git_branch_list(local = FALSE, repo = root)
  any(vapply(
    branches$commit,
    \(tip) {
      identical(tip, id) ||
        isTRUE(gert::git_commit_descendant_of(
          ancestor = id,
          ref = tip,
          repo = root
        ))
    },
    logical(1)
  ))
}
