#' Finish or abandon a merge, rebase, revert or cherry-pick
#'
#' When Git cannot combine two sets of changes by itself (a *conflict*), it
#' stops half way and waits for you. `git.status()` says so, and these two
#' commands are the way out:
#'
#' * `git.continue()` finishes the job once you have fixed every conflict.
#' * `git.abort()` abandons it and puts everything back the way it was before
#'   you started.
#'
#' They work for a merge ([git.merge()], `git.pull(merge = TRUE)`), a rebase
#' ([git.rebase()], `git.pull(rebase = TRUE)`), a revert ([git.revert()]) or
#' a cherry-pick ([git.cherry_pick()]).
#' Continuing a cherry-pick also applies the remaining commits until Git
#' finishes or stops again. [git.cherry_skip()] discards the current attempt
#' and resumes. Aborting undoes all picks in the active sequence.
#'
#' **Fixing a conflict, step by step**
#'
#' The quickest way is [git.resolve()], which asks which version to keep at each
#' clash and stages the result. To do it by hand instead:
#'
#' 1. Run `git.conflicts()` to list the files.
#' 2. Open each file. Git has marked the clashing lines like this:
#'    ```
#'    <<<<<<< yours
#'    the line as you wrote it
#'    =======
#'    the line as the other side wrote it
#'    >>>>>>> theirs
#'    ```
#'    Edit the file so it holds exactly what you want, and delete the three
#'    marker lines.
#' 3. Run `git.stage()` or `git.add()` to tell Git the file is sorted out.
#' 4. When every file is done, run `git.continue()`.
#'
#' `git.continue()` will not carry on while any file still lists a conflict or
#' still contains the marker lines, so a half-fixed file cannot be committed by
#' accident.
#'
#' @param confirm Set to `FALSE` to skip the confirmation question (scripts).
#' @param repo Path to the repository.
#'
#' @return Both invisibly return `TRUE` when they did something and `FALSE`
#'   when there was nothing in progress or conflicts remain.
#' @family branching
#' @export
#' @examples
#' # Two branches that edit the same line
#' repo <- git.sandbox()
#' git.branch_new("feature", repo = repo)
#' writeLines("feature version", file.path(repo, "README.md"))
#' git.commit("Feature edit", repo = repo)
#' git.switch("main", repo = repo)
#' writeLines("main version", file.path(repo, "README.md"))
#' git.commit("Main edit", repo = repo)
#' git.merge("feature", repo = repo) # stops on the conflict
#' git.abort(confirm = FALSE, repo = repo) # ...and we change our mind
git.continue <- function(repo = ".") {
  root <- repo_root(repo)
  op <- operation_in_progress(root)
  if (is.na(op) && squash_pending(root)) {
    cli::cli_alert_info(
      "A squash merge is finished with a commit: settle any conflicts with {.code git.resolve()}, then run {.code git.commit(\"...\")}. {.code git.abort()} backs out."
    )
    return(invisible(FALSE))
  }
  if (is.na(op)) {
    cli::cli_alert_info(
      "Nothing is in progress, so there is nothing to continue."
    )
    return(invisible(FALSE))
  }
  conflicts <- conflict_table(root)
  if (nrow(conflicts) > 0) {
    files <- conflict_paths(conflicts)
    cli::cli_alert_danger(
      "{length(files)} file{?s} still {?has/have} unresolved conflicts."
    )
    cli::cat_bullet(files, bullet = "cross")
    cli::cli_bullets(c(
      "i" = "Settle them with {.code git.resolve()}, or fix each file yourself and tell Git with {.code git.stage()} or {.code git.add()}. Then run {.code git.continue()} again.",
      "i" = "Or go back to how things were: {.code git.abort()}."
    ))
    return(invisible(FALSE))
  }
  marked <- files_with_markers(root)
  if (length(marked)) {
    marker <- strrep("<", 7)
    cli::cli_alert_danger(
      "{length(marked)} file{?s} still contain{?s/} conflict markers ({.code {marker}})."
    )
    cli::cat_bullet(marked, bullet = "cross")
    cli::cli_bullets(c(
      "i" = "{cli::qty(length(marked))}Edit {?it/them} so only the text you want remains, then run {.code git.stage()} or {.code git.add()}, and then {.code git.continue()}.",
      "i" = "Nothing was committed."
    ))
    return(invisible(FALSE))
  }

  if (op == "cherry-pick") {
    return(run_cherry_pick(root, "--continue"))
  }
  if (op == "merge") {
    check_identity(root)
    msg <- merge_message(root)
    tryCatch(
      gert::git_commit(msg, repo = root),
      error = function(e) explain_error(e, "finish the merge")
    )
    cli::cli_alert_success("Merge finished.")
  } else {
    res <- git_cli(c(op, "--continue"), root, ok_fail = TRUE)
    again <- conflict_table(root)
    if (nrow(again) > 0) {
      cli::cli_alert_info(
        "That step is done, and the next one has conflicts too."
      )
      report_conflicts(again, kind = op)
      return(invisible(FALSE))
    }
    if (res$status != 0) {
      err <- trimws(paste(res$stderr, res$stdout))
      cli::cli_abort(c(
        "The {op} could not continue.",
        "x" = "{err}",
        "i" = "Check {.code git.status()}, or go back with {.code git.abort()}."
      ))
    }
    cli::cli_alert_success("{tools::toTitleCase(op)} finished.")
  }
  info <- repo_info(root)
  if (!is.na(info$upstream)) {
    cli::cli_alert_info(
      "This is saved on your computer only. Run {.code git.push()} to share it. Changed your mind? {.code git.undo()} moves your branch back to where it was before."
    )
  }
  invisible(TRUE)
}

#' @rdname git.continue
#' @export
git.abort <- function(confirm = TRUE, repo = ".") {
  root <- repo_root(repo)
  op <- operation_in_progress(root)
  if (is.na(op) && squash_pending(root)) {
    return(abort_squash(root, confirm))
  }
  if (is.na(op)) {
    cli::cli_alert_info("Nothing is in progress, so there is nothing to abort.")
    return(invisible(FALSE))
  }
  confirm_action(
    what = paste0(
      "abandon the ",
      op,
      " in progress and discard any conflict fixes you have made so far",
      if (op == "cherry-pick") {
        ", including all commits applied by this sequence"
      }
    ),
    confirm = confirm
  )
  if (op == "merge") {
    tryCatch(
      gert::git_merge_abort(repo = root),
      error = function(e) explain_error(e, "abort the merge")
    )
  } else {
    git_cli(c(op, "--abort"), root)
  }
  cli::cli_alert_success(
    "The {op} was abandoned. Everything is back to how it was before you started."
  )
  invisible(TRUE)
}

# git.merge() refuses to start with uncommitted changes, so going back to the
# last commit loses only the squash and any fixes made to it since.
abort_squash <- function(root, confirm, call = rlang::caller_env()) {
  confirm_action(
    what = "abandon the squash merge and discard any conflict fixes you have made so far",
    confirm = confirm,
    call = call
  )
  gert::git_reset_hard("HEAD", repo = root)
  unlink(file.path(git_dir(root), "SQUASH_MSG"))
  cli::cli_alert_success(
    "The squash merge was abandoned. Your branch is back to how it was before."
  )
  invisible(TRUE)
}

# Files that are staged but still contain Git's conflict markers, i.e. were
# marked "resolved" without being fixed.
files_with_markers <- function(root) {
  st <- staged_status(root)
  files <- unique(st$file[st$status != "deleted"])
  hits <- character()
  for (f in files) {
    path <- file.path(root, f)
    if (!file.exists(path) || isTRUE(file.size(path) > 2e6)) {
      next
    }
    lines <- staged_lines(root, f)
    if (any(grepl("^<{7}( |$)", lines)) && any(grepl("^>{7}( |$)", lines))) {
      hits <- c(hits, f)
    }
  }
  hits
}

# A staged file as it will be committed, which may be older than the copy on
# disk. Without the git program only the disk copy can be read.
staged_lines <- function(root, file) {
  if (git_available()) {
    res <- tryCatch(
      git_cli(c("show", paste0(":", file)), root, ok_fail = TRUE),
      error = function(e) NULL
    )
    if (!is.null(res) && res$status == 0) {
      return(strsplit(res$stdout, "\r?\n", useBytes = TRUE)[[1]])
    }
  }
  tryCatch(
    suppressWarnings(readLines(file.path(root, file), warn = FALSE)),
    error = function(e) character()
  )
}

check_no_markers <- function(root, call = rlang::caller_env()) {
  marked <- files_with_markers(root)
  if (length(marked) == 0) {
    return(invisible())
  }
  marker <- strrep("<", 7)
  cli::cli_abort(
    c(
      "{length(marked)} staged file{?s} still contain{?s/} conflict markers ({.code {marker}}): {.file {marked}}. Nothing was committed.",
      "i" = "Edit so only the text you want remains, then run {.code git.add()} and try again."
    ),
    call = call
  )
}

# The branch (other than the current one) that points at the commit being
# merged in, or NA. Git's own markers carry a raw commit id instead.
other_side_name <- function(root) {
  head_file <- file.path(git_dir(root), "MERGE_HEAD")
  if (!file.exists(head_file)) {
    return(NA_character_)
  }
  other <- trimws(readLines(head_file, n = 1L, warn = FALSE))
  branches <- tryCatch(
    gert::git_branch_list(local = NULL, repo = root),
    error = function(e) NULL
  )
  if (is.null(branches)) {
    return(NA_character_)
  }
  hits <- setdiff(
    branches$name[branches$commit == other],
    repo_info(root)$branch
  )
  if (length(hits)) hits[1] else NA_character_
}

# "Merged origin/main into main": name the other side by a branch that points at
# it, rather than the raw id libgit2 puts in MERGE_MSG.
merge_message <- function(root) {
  info <- repo_info(root)
  name <- other_side_name(root)
  if (!is.na(name) && !is.na(info$branch)) {
    return(paste0("Merged ", name, " into ", info$branch))
  }
  msg_file <- file.path(git_dir(root), "MERGE_MSG")
  msg <- if (file.exists(msg_file)) {
    first_line(readLines(msg_file, n = 1L, warn = FALSE))
  } else {
    ""
  }
  if (nzchar(msg)) msg else "Merge"
}
