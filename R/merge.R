#' Combine branches: merge and rebase
#'
#' * `git.merge()` brings another branch's commits into the branch you are on.
#' * `git.merge_abort()` backs out of a merge that hit conflicts.
#' * `git.conflicts()` lists files that still have unresolved conflicts.
#' * `git.rebase()` replays your commits on top of another branch (by default
#'   the remote copy of your current branch). It produces a tidier history but
#'   *rewrites your commits*, so easygit asks first.
#'
#' None of these resolve conflicts for you. If Git cannot combine changes
#' automatically, easygit stops, lists the files, and explains how to continue
#' or go back.
#'
#' @param branch Branch to merge into the current one.
#' @param squash Combine all of the branch's commits into one (staged, not yet
#'   committed).
#' @param onto Branch to rebase on. `NULL` uses the upstream of the current
#'   branch.
#' @param confirm Set to `FALSE` to skip confirmation questions (scripts).
#' @param repo Path to the repository.
#'
#' @return `git.merge()` invisibly returns `TRUE` for a clean merge and
#'   `FALSE` if it stopped on conflicts. `git.conflicts()` returns a tibble of
#'   conflicting files. `git.rebase()` invisibly returns the number of commits
#'   replayed.
#' @family branching
#' @export
#' @examples
#' repo <- git.sandbox()
#' git.branch_new("feature", repo = repo)
#' writeLines("new idea", file.path(repo, "idea.txt"))
#' git.commit("Add an idea", repo = repo)
#' git.switch("main", repo = repo)
#' git.merge("feature", repo = repo)
git.merge <- function(branch, squash = FALSE, repo = ".") {
  root <- repo_root(repo)
  info <- repo_info(root)
  if (missing(branch)) branch <- NULL
  if (!is.character(branch) || length(branch) != 1 || !nzchar(branch)) {
    cli::cli_abort("Say which branch to merge, e.g. {.code git.merge(\"feature\")}.")
  }
  if (identical(branch, info$branch)) {
    cli::cli_abort("You can't merge a branch into itself.")
  }
  if (has_tracked_changes(root)) {
    cli::cli_abort(c(
      "You have uncommitted changes, which could be tangled up in the merge.",
      "i" = "Save them with {.code git.commit()} or set them aside with {.code git.stash()} first."
    ))
  }
  analysis <- tryCatch(
    gert::git_merge_analysis(branch, repo = root),
    error = function(e) explain_error(e, paste0("look up branch ", branch))
  )
  if ("up_to_date" %in% analysis) {
    cli::cli_alert_success("Already up to date. {.field {branch}} has nothing new for {.field {info$branch}}.")
    return(invisible(TRUE))
  }
  incoming <- tryCatch(gert::git_log(ref = branch, max = 50, repo = root), error = function(e) NULL)
  if (!is.null(incoming)) {
    mine <- gert::git_log(max = 500, repo = root)$commit
    new <- incoming[!incoming$commit %in% mine, , drop = FALSE]
    n_new <- nrow(new)
    kind <- if ("fastforward" %in% analysis) "a simple fast-forward" else "a merge commit"
    cli::cli_alert_info("Merging {.field {branch}} into {.field {info$branch}}: {n_new} new commit{?s}, as {kind}.")
    cli::cat_bullet(paste(short_id(new$commit), first_line(new$message))[seq_len(min(n_new, 10L))])
  }

  tryCatch(
    gert::git_merge(branch, commit = !squash, squash = squash, repo = root),
    error = function(e) explain_error(e, paste0("merge ", branch))
  )
  conflicts <- gert::git_conflicts(repo = root)
  if (nrow(conflicts) > 0) {
    report_conflicts(conflicts)
    return(invisible(FALSE))
  }
  if (squash) {
    cli::cli_alert_success("Squashed {.field {branch}} into your working folder. Review it, then run {.code git.commit()}.")
  } else {
    cli::cli_alert_success("Merged {.field {branch}} into {.field {info$branch}}.")
    cli::cli_alert_info("This is saved on your computer only. Run {.code git.push()} to share it.")
  }
  invisible(TRUE)
}

#' @rdname git.merge
#' @export
git.merge_abort <- function(confirm = TRUE, repo = ".") {
  root <- repo_root(repo)
  conflicts <- gert::git_conflicts(repo = root)
  merging <- file.exists(file.path(root, ".git", "MERGE_HEAD"))
  if (!merging && nrow(conflicts) == 0) {
    cli::cli_alert_info("No merge is in progress. Nothing to abort.")
    return(invisible(FALSE))
  }
  confirm_action(
    what = "abandon the merge in progress and discard any conflict fixes you have made so far",
    confirm = confirm
  )
  tryCatch(
    gert::git_merge_abort(repo = root),
    error = function(e) explain_error(e, "abort the merge")
  )
  cli::cli_alert_success("Merge abandoned. Your branch is back to how it was before.")
  invisible(TRUE)
}

#' @rdname git.merge
#' @export
git.conflicts <- function(repo = ".") {
  root <- repo_root(repo)
  out <- tibble::as_tibble(gert::git_conflicts(repo = root))
  if (nrow(out) == 0) {
    cli::cli_alert_success("No conflicts.")
  }
  out
}

#' @rdname git.merge
#' @export
git.rebase <- function(onto = NULL, confirm = TRUE, repo = ".") {
  root <- repo_root(repo)
  info <- repo_info(root)
  target <- onto %||% info$upstream
  if (is.null(target) || is.na(target)) {
    cli::cli_abort(c(
      "Rebase onto what? This branch has no remote copy to follow.",
      "i" = "Name a branch, e.g. {.code git.rebase(\"main\")}."
    ))
  }
  if (has_tracked_changes(root)) {
    cli::cli_abort(c(
      "You have uncommitted changes.",
      "i" = "Save them with {.code git.commit()} or set them aside with {.code git.stash()} first."
    ))
  }
  plan <- tryCatch(
    gert::git_rebase_list(upstream = target, repo = root),
    error = function(e) explain_error(e, paste0("plan a rebase onto ", target))
  )
  target_id <- tryCatch(
    gert::git_commit_id(target, repo = root),
    error = function(e) explain_error(e, paste0("look up ", target))
  )
  already_on_top <- identical(target_id, info$commit) ||
    isTRUE(gert::git_commit_descendant_of(ancestor = target_id, ref = "HEAD", repo = root))
  if (nrow(plan) == 0 || already_on_top) {
    cli::cli_alert_success("Nothing to rebase: your commits already sit on top of {.field {target}}.")
    return(invisible(0L))
  }
  ab <- ahead_behind(root)
  shared <- !is.na(info$upstream) && !is.na(ab[["ahead"]]) && ab[["ahead"]] < nrow(plan)
  what <- paste0(
    "rewrite ", nrow(plan), " of your commit", if (nrow(plan) != 1) "s",
    " so they sit on top of ", target,
    if (shared) ". Some of them are already on the remote, so you would need a force push afterwards"
  )
  confirm_action(
    what = what,
    details = paste(short_id(plan$commit), "(will get a new id)"),
    level = if (shared) 2L else 1L,
    confirm = confirm
  )
  res <- tryCatch(
    gert::git_rebase_commit(upstream = target, repo = root),
    error = function(e) {
      cli::cli_abort(c(
        "The rebase stopped: {conditionMessage(e)}",
        "i" = "Check {.code git.status()}. Your original commits are still safe in {.code git.history()} of the branch you started from."
      ))
    }
  )
  cli::cli_alert_success("Replayed {nrow(plan)} commit{?s} onto {.field {target}}.")
  invisible(nrow(plan))
}
