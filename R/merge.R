#' Combine branches: merge and rebase
#'
#' * `git.merge()` brings another branch's commits into the branch you are on.
#' * `git.update()` fetches the server's newest copy of a branch (the main
#'   branch unless you name another) and merges it into the branch you are on.
#'   It is the one-command way to catch your branch up.
#' * `git.merge_abort()` backs out of a merge that hit conflicts.
#' * `git.conflicts()` lists files that still have unresolved conflicts.
#' * `git.rebase()` replays your commits on top of another branch (by default
#'   the remote copy of your current branch). It produces a tidier history but
#'   *rewrites your commits*, so easygit asks first. If you have no commits of
#'   your own, it just moves your branch forward.
#'
#' A squash merge that stops on conflicts is finished with [git.commit()], not
#' [git.continue()]. [git.abort()] backs out of it.
#'
#' None of these resolve conflicts for you. If Git cannot combine changes
#' automatically, easygit stops, lists the files, and explains how to continue
#' ([git.continue()]) or go back ([git.abort()]).
#'
#' @section Merge or rebase?:
#' Both combine two lines of work. A **merge** keeps both histories exactly as
#' they happened and adds one extra "merge commit" where they meet: nothing is
#' rewritten, so it is always safe. A **rebase** picks your commits up and sets
#' them down again on top of the other work, so the history reads as one
#' straight line. That is tidier, but your commits get new ids, so only rebase
#' commits you have not shared yet. When in doubt, merge.
#'
#' @section Fast-forwarding:
#' When your branch has nothing the other branch lacks, there is nothing to
#' combine: Git just moves your branch forward to the other branch's tip. That
#' is a *fast-forward*, and it is what `git.merge()` does by default whenever it
#' can. Use `ff = "only"` to refuse anything but a fast-forward, or
#' `ff = "never"` to always record a merge commit.
#'
#' @param branch Branch to merge into the current one. For `git.update()`, the
#'   branch to catch up with; `NULL` uses `main`, or `master` if that is what
#'   the server has.
#' @param remote Remote to fetch from in `git.update()`. `NULL` uses the usual
#'   one.
#' @param squash Combine all of the branch's commits into one (staged, not yet
#'   committed).
#' @param ff How to treat a fast-forward: `"auto"` (the default) fast-forwards
#'   when possible and makes a merge commit when it must; `"only"` stops unless
#'   a fast-forward is possible; `"never"` always makes a merge commit.
#' @param onto Branch to rebase on. `NULL` uses the upstream of the current
#'   branch.
#' @param confirm Set to `FALSE` to skip confirmation questions (scripts).
#' @param repo Path to the repository.
#'
#' @return `git.merge()` invisibly returns `TRUE` for a clean merge and
#'   `FALSE` if it stopped on conflicts. `git.conflicts()` returns a tibble of
#'   conflicting files. `git.rebase()` invisibly returns the number of commits
#'   replayed (`NA` if it stopped on conflicts).
#' @family branching
#' @seealso [git.continue()] and [git.abort()] to finish or abandon a merge or
#'   rebase that stopped on conflicts, and [git.undo()] to take back one that
#'   finished.
#' @export
#' @examples
#' repo <- git.sandbox()
#' git.branch_new("feature", repo = repo)
#' writeLines("new idea", file.path(repo, "idea.txt"))
#' git.commit("Add an idea", repo = repo)
#' git.switch("main", repo = repo)
#' git.merge("feature", repo = repo)
#'
#' # On a branch that has fallen behind the server's main branch:
#' # git.update()
git.merge <- function(
  branch,
  squash = FALSE,
  ff = c("auto", "only", "never"),
  repo = "."
) {
  ff <- rlang::arg_match(ff)
  root <- repo_root(repo)
  info <- repo_info(root)
  if (missing(branch)) {
    branch <- NULL
  }
  if (!is.character(branch) || length(branch) != 1 || !nzchar(branch)) {
    cli::cli_abort(
      "Say which branch to merge, e.g. {.code git.merge(\"feature\")}."
    )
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
    cli::cli_alert_success(
      "Already up to date. {.field {branch}} has nothing new for {.field {info$branch}}."
    )
    return(invisible(TRUE))
  }
  can_fast_forward <- "fastforward" %in% analysis
  if (ff == "only" && !can_fast_forward) {
    cli::cli_abort(c(
      "{.field {branch}} cannot be fast-forwarded: both branches have commits the other lacks. (A fast-forward just moves a branch forward to catch up, which only works when it has nothing the other branch lacks.)",
      "i" = "Combine them with a merge commit: {.code git.merge(\"{branch}\")}.",
      "i" = "Or replay your commits on top of it first: {.code git.rebase(\"{branch}\")}."
    ))
  }
  incoming <- tryCatch(
    gert::git_log(ref = branch, max = 50, repo = root),
    error = function(e) NULL
  )
  if (!is.null(incoming)) {
    mine <- gert::git_log(max = 500, repo = root)$commit
    new <- incoming[!incoming$commit %in% mine, , drop = FALSE]
    n_new <- nrow(new)
    kind <- if (can_fast_forward && ff != "never") {
      "a fast-forward (your branch just moves forward, with no new merge commit)"
    } else {
      "a merge commit"
    }
    cli::cli_alert_info(
      "Merging {.field {branch}} into {.field {info$branch}}: {n_new} new commit{?s}, as {kind}."
    )
    cli::cat_bullet(paste(
      short_id(new$commit),
      first_line(new$message)
    )[seq_len(min(n_new, 10L))])
  }

  if (ff == "never" && can_fast_forward && !squash) {
    # libgit2 always fast-forwards when it can, so ask the git program for the
    # merge commit.
    res <- git_cli(
      c("merge", "--no-ff", "--no-edit", branch),
      root,
      ok_fail = TRUE
    )
    if (res$status != 0 && nrow(conflict_table(root)) == 0) {
      err <- trimws(paste(res$stderr, res$stdout))
      cli::cli_abort(c(
        "Git would not merge {.field {branch}}, so nothing was merged.",
        "x" = "{err}"
      ))
    }
  } else {
    tryCatch(
      gert::git_merge(branch, commit = !squash, squash = squash, repo = root),
      error = function(e) explain_error(e, paste0("merge ", branch))
    )
  }
  if (squash) {
    writeLines(
      paste("Squashed", branch),
      file.path(git_dir(root), "SQUASH_MSG")
    )
  }
  conflicts <- conflict_table(root)
  if (nrow(conflicts) > 0) {
    report_conflicts(conflicts, kind = if (squash) "squash merge" else "merge")
    return(invisible(FALSE))
  }
  if (squash) {
    cli::cli_alert_success(
      "Squashed {.field {branch}} into your working folder. Review it, then run {.code git.commit()}."
    )
  } else {
    cli::cli_alert_success(
      "Merged {.field {branch}} into {.field {info$branch}}."
    )
    cli::cli_alert_info(
      "This is saved on your computer only. Run {.code git.push()} to share it. Changed your mind? {.code git.undo()} moves your branch back to where it was before."
    )
  }
  invisible(TRUE)
}

#' @rdname git.merge
#' @export
git.update <- function(branch = NULL, remote = NULL, repo = ".") {
  root <- repo_root(repo)
  info <- repo_info(root)
  remotes <- gert::git_remote_list(repo = root)
  if (nrow(remotes) == 0) {
    cli::cli_abort(c(
      "This repository has no remote to catch up with.",
      "i" = "Add one with {.code git.remote_add(\"<url>\")}."
    ))
  }
  remote <- remote %||% default_remote(info, remotes)
  tryCatch(
    gert_fetch(remote = remote, verbose = FALSE, repo = root),
    error = function(e) explain_error(e, "check the remote for updates")
  )
  prefix <- paste0(remote, "/")
  known <- gert::git_branch_list(local = FALSE, repo = root)$name
  known <- substring(known[startsWith(known, prefix)], nchar(prefix) + 1L)
  if (is.null(branch)) {
    branch <- intersect(c("main", "master"), known)[1]
    if (is.na(branch)) {
      cli::cli_abort(c(
        "{.field {remote}} has no {.field main} or {.field master} branch.",
        "i" = "Say which one to catch up with, e.g. {.code git.update(\"develop\")}."
      ))
    }
  } else if (!branch %in% known) {
    cli::cli_abort(c(
      "{.field {remote}} has no branch called {.field {branch}}.",
      "i" = "See the branches with {.code git.branch()}."
    ))
  }
  git.merge(paste0(prefix, branch), repo = root)
}

#' @rdname git.merge
#' @export
git.merge_abort <- function(confirm = TRUE, repo = ".") {
  root <- repo_root(repo)
  op <- operation_in_progress(root)
  if (identical(op, "merge")) {
    confirm_action(
      what = "abandon the merge in progress and discard any conflict fixes you have made so far",
      confirm = confirm
    )
    tryCatch(
      gert::git_merge_abort(repo = root),
      error = function(e) explain_error(e, "abort the merge")
    )
    cli::cli_alert_success(
      "Merge abandoned. Your branch is back to how it was before."
    )
    return(invisible(TRUE))
  }
  if (!is.na(op)) {
    cli::cli_abort(c(
      "This is a {op}, not a merge. Nothing was changed.",
      "i" = "Back out of it with {.code git.abort()}."
    ))
  }
  if (squash_pending(root)) {
    return(abort_squash(root, confirm))
  }
  if (nrow(conflict_table(root)) > 0) {
    cli::cli_abort(c(
      "These conflicts do not come from a merge (restoring a stash can cause them). Nothing was changed.",
      "i" = "Settle them with {.code git.resolve()}. A stash that conflicted is still on the shelf."
    ))
  }
  cli::cli_alert_info("No merge is in progress. Nothing to abort.")
  invisible(FALSE)
}

#' @rdname git.merge
#' @export
git.conflicts <- function(repo = ".") {
  root <- repo_root(repo)
  out <- conflict_table(root)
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
  check_nothing_pending(root, "rebase")
  res <- rebase_onto(root, info, target, confirm)
  invisible(res$replayed)
}

# Replay the current branch's own commits on top of `target`. Returns
# list(status = "nothing" | "done" | "conflict", replayed = <count or NA>).
#
# libgit2 (through gert) rebases all-or-nothing: if any commit conflicts it
# backs out and leaves the branch exactly as it was. When that happens we hand
# over to the git program, which stops at the conflict and lets the person fix
# it, then git.continue() or git.abort().
rebase_onto <- function(
  root,
  info,
  target,
  confirm = TRUE,
  call = rlang::caller_env()
) {
  plan <- tryCatch(
    gert::git_rebase_list(upstream = target, repo = root),
    error = function(e) explain_error(e, paste0("plan a rebase onto ", target))
  )
  target_id <- tryCatch(
    gert::git_commit_id(target, repo = root),
    error = function(e) explain_error(e, paste0("look up ", target))
  )
  already_on_top <- identical(target_id, info$commit) ||
    isTRUE(gert::git_commit_descendant_of(
      ancestor = target_id,
      ref = "HEAD",
      repo = root
    ))
  behind_only <- !already_on_top &&
    isTRUE(gert::git_commit_descendant_of(
      ancestor = info$commit,
      ref = target_id,
      repo = root
    ))
  if (behind_only) {
    gert::git_merge(target_id, commit = TRUE, repo = root)
    cli::cli_alert_success(
      "Moved your branch forward to {.field {target}}. You had no commits of your own to replay."
    )
    return(list(status = "done", replayed = 0L))
  }
  if (nrow(plan) == 0 || already_on_top) {
    cli::cli_alert_success(
      "Nothing to rebase: your commits already sit on top of {.field {target}}."
    )
    return(list(status = "nothing", replayed = 0L))
  }
  ab <- ahead_behind(root)
  shared <- !is.na(info$upstream) &&
    !is.na(ab[["ahead"]]) &&
    ab[["ahead"]] < nrow(plan)
  what <- paste0(
    "rewrite ",
    nrow(plan),
    " of your commit",
    if (nrow(plan) != 1) "s",
    " so they sit on top of ",
    target,
    if (shared) {
      ". Some of them are already on the remote, so you would need a force push afterwards"
    }
  )
  confirm_action(
    what = what,
    details = paste(short_id(plan$commit), "(will get a new id)"),
    level = if (shared) 2L else 1L,
    confirm = confirm,
    call = call
  )
  res <- tryCatch(
    gert::git_rebase_commit(upstream = target, repo = root),
    error = function(e) e
  )
  if (inherits(res, "error")) {
    unchanged <- identical(
      tryCatch(gert::git_commit_id("HEAD", repo = root), error = function(e) {
        NA
      }),
      info$commit
    )
    if (
      unchanged && grepl("conflict", conditionMessage(res), ignore.case = TRUE)
    ) {
      return(rebase_with_conflicts(root, target, call))
    }
    cli::cli_abort(
      c(
        "The rebase stopped: {conditionMessage(res)}",
        "i" = if (unchanged) {
          "Nothing was changed."
        } else {
          "Check {.code git.status()}. You can go back with {.code git.undo()}."
        }
      ),
      call = call
    )
  }
  cli::cli_alert_success(
    "Replayed {nrow(plan)} commit{?s} onto {.field {target}}."
  )
  list(status = "done", replayed = nrow(plan))
}

rebase_with_conflicts <- function(root, target, call = rlang::caller_env()) {
  cli::cli_alert_warning(
    "Your commits and the new ones on {.field {target}} change some of the same lines."
  )
  if (!git_available()) {
    cli::cli_abort(
      c(
        "easygit cannot replay them automatically, and stepping through the conflicts needs the {.code git} program, which was not found.",
        "i" = "Nothing was changed.",
        "i" = "Combine them with a merge instead: {.code git.merge(\"{target}\")} (or {.code git.pull(merge = TRUE)})."
      ),
      call = call
    )
  }
  res <- git_cli(c("rebase", target), root, ok_fail = TRUE)
  conflicts <- conflict_table(root)
  if (nrow(conflicts) > 0) {
    report_conflicts(conflicts, kind = "rebase")
    return(list(status = "conflict", replayed = NA_integer_))
  }
  if (res$status != 0) {
    err <- trimws(res$stderr)
    cli::cli_abort(
      c(
        "The rebase stopped.",
        "x" = "{err}",
        "i" = "Check {.code git.status()}. Run {.code git.abort()} to go back to how things were."
      ),
      call = call
    )
  }
  cli::cli_alert_success("Replayed your commits onto {.field {target}}.")
  list(status = "done", replayed = NA_integer_)
}

# Refuse to start a merge or rebase while something else is half done or while
# uncommitted edits could be tangled up in it.
check_nothing_pending <- function(root, what, call = rlang::caller_env()) {
  op <- operation_in_progress(root)
  if (!is.na(op)) {
    cli::cli_abort(
      c(
        "A {op} is already in progress, so a new {what} cannot start.",
        "i" = "Fix any conflicts, then run {.code git.continue()} to finish it. Or run {.code git.abort()} to cancel it and put everything back as it was."
      ),
      call = call
    )
  }
  if (has_tracked_changes(root)) {
    cli::cli_abort(
      c(
        "You have uncommitted changes.",
        "i" = "Save them with {.code git.commit()} or set them aside with {.code git.stash()} first."
      ),
      call = call
    )
  }
  invisible(TRUE)
}
