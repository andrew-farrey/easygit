#' Compare patches and copy a single commit between branches
#'
#' Use `git.cherry()` to see which changes on `head` have already reached
#' `upstream`, even under different commit IDs. Use `git.cherry_pick()` to
#' apply one change to the branch you currently have checked out.
#'
#' @param upstream Branch, tag or commit to compare against. Defaults to the
#'   current branch's configured upstream. Supply a name such as `"main"` if
#'   the branch has no upstream.
#' @param head Source branch or commit. Defaults to the current checkout.
#' @param limit Optional lower boundary on the source history. Excludes that
#'   commit and its ancestors from the candidates.
#' @param commit One full or abbreviated commit ID, branch, tag or revision
#'   such as `"feature~1"`. A branch name selects only its tip. Ranges and
#'   merge commits are unsupported.
#' @param confirm Ask before applying the change. Scripts must explicitly
#'   set this to `FALSE` after reviewing the selection.
#' @param repo Path inside the local repository.
#'
#' @details
#' Both commands require the Git program on PATH and work locally.
#' Run [git.fetch()] first to refresh remote-tracking names.
#'
#' ## Reading the comparison
#' `git.cherry("main", "feature")` lists non-merge commits reachable from
#' feature but absent from main's history. Git marks a commit with `-` if
#' it finds an equivalent patch on the other side of the divergence and
#' with `+` otherwise. Shared commits disappear from the list altogether.
#' Git ignores whitespace and line numbers when comparing patches. A squash,
#' manual edit or conflict resolution can change the match. A later revert
#' can also undo a matched change. Inspect the diff before deciding.
#'
#' ## Applying a change
#' Switch to the destination with [git.switch()] and save or stash tracked
#' edits first. Move untracked files (including ignored files) out of the
#' way if the patch adds a file at the same path. The preview shows the
#' source, destination and file statistics.
#' Git keeps the original author and message and normally creates a new ID.
#' The source branch stays in place. Review [git.history()] and test the
#' result before using [git.push()].
#'
#' If Git stops, inspect [git.conflicts()]. Resolve the files with
#' [git.resolve()] or edit and stage them with [git.stage()], then call
#' [git.continue()]. Use [git.abort()] to abandon the pick, including when
#' the change is already present and Git stops with an empty patch.
#'
#' @return `git.cherry()` invisibly returns a tibble with character columns
#'   `sign`, `commit` (full ID), `subject` and a logical `equivalent` column.
#'   `git.cherry_pick()` invisibly returns `TRUE` after committing locally or
#'   `FALSE` if Git paused for conflicts or an empty change.
#' @family branching
#' @examples
#' if (nzchar(Sys.which("git"))) {
#'   repo <- git.sandbox()
#'   git.branch_new("feature", repo = repo)
#'   writeLines("rate <- cases / population", file.path(repo, "rate.R"))
#'   git.commit("Correct the denominator", repo = repo)
#'   git.switch("main", repo = repo)
#'   changes <- git.cherry("main", "feature", repo = repo)
#'   git.cherry_pick(changes$commit[[1]], confirm = FALSE, repo = repo)
#' }
#' @export
git.cherry <- function(
  upstream = NULL,
  head = "HEAD",
  limit = NULL,
  repo = "."
) {
  root <- repo_root(repo)
  if (is.null(upstream)) {
    upstream <- repo_info(root)$upstream_ref
    if (is.na(upstream)) {
      cli::cli_abort(
        'No upstream is configured. Try {.code git.cherry("main")}.'
      )
    }
  }
  base <- cherry_revision(upstream, root)
  source_id <- cherry_revision(head, root)
  if (!is.null(limit)) {
    limit <- cherry_revision(limit, root)
  }
  result <- git_cli(
    c("cherry", "-v", "--abbrev=64", base, source_id, limit),
    root
  )
  lines <- strsplit(result$stdout, "\n", fixed = TRUE)[[1]]
  changes <- tibble::tibble(
    sign = substr(lines, 1, 1),
    commit = sub("^. ([[:xdigit:]]+).*", "\\1", lines),
    subject = sub("^. [[:xdigit:]]+ ?", "", lines),
    equivalent = sign == "-"
  )
  if (nrow(changes)) {
    cli::cli_text(
      "{head} compared with {upstream} (+ new patch, - equivalent patch)"
    )
    cli::cat_line(sprintf(
      "%s %s %s",
      changes$sign,
      short_id(changes$commit),
      changes$subject
    ))
  } else {
    cli::cli_alert_info("No commits to compare on {head} against {upstream}.")
  }
  invisible(changes)
}

#' @rdname git.cherry
#' @export
git.cherry_pick <- function(commit, confirm = TRUE, repo = ".") {
  root <- repo_root(repo)
  check_nothing_pending(root, "cherry-pick")
  branch <- trimws(git_cli(c("branch", "--show-current"), root)$stdout)
  if (!nzchar(branch)) {
    cli::cli_abort(
      "Switch to a destination branch with {.code git.switch()} first."
    )
  }
  id <- cherry_revision(commit, root)
  parents <- git_cli(c("show", "-s", "--format=%P", id), root)$stdout
  if (grepl(" ", parents, fixed = TRUE)) {
    cli::cli_abort(
      "A merge commit has multiple parents. Choose an individual commit instead."
    )
  }
  check_identity(root)
  check_cherry_paths(root, id)
  preview <- git_cli(c("show", "--stat", "--format=%h %s", id), root)
  cli::cli_h2("Cherry-pick onto {branch}")
  cli::cat_line(trimws(preview$stdout))
  confirm_action(
    what = paste("apply", short_id(id), "to", branch, "and commit locally"),
    confirm = confirm
  )
  result <- git_cli(
    c("-c", "rerere.enabled=false", "cherry-pick", "--no-edit", id),
    root,
    ok_fail = TRUE
  )
  if (result$status != 0) {
    conflicts <- conflict_table(root)
    if (nrow(conflicts)) {
      report_conflicts(conflicts, kind = "cherry-pick")
      return(invisible(FALSE))
    }
    reason <- trimws(paste(result$stderr, result$stdout))
    if (identical(operation_in_progress(root), "cherry-pick")) {
      cli::cli_alert_warning("Cherry-pick paused. {reason}")
      cli::cli_alert_info(
        "Check {.code git.status()}. If the patch is empty, run {.code git.abort()}."
      )
      return(invisible(FALSE))
    }
    cli::cli_abort("Could not cherry-pick {short_id(id)}. {reason}")
  }
  cli::cli_alert_success(
    "Committed locally on {branch}. Run {.code git.push()} to share it."
  )
  invisible(TRUE)
}

# Git can replace ignored files without warning. Treat renames as additions
# at the destination and check the parent directories for file collisions.
check_cherry_paths <- function(root, id) {
  args <- c(
    "diff-tree",
    "--root",
    "-r",
    "--no-commit-id",
    "--no-renames",
    "--diff-filter=A",
    "--name-only",
    id
  )
  added <- strsplit(git_cli(args, root)$stdout, "\n", fixed = TRUE)[[1]]
  if (any(startsWith(added, '"'))) {
    cli::cli_abort("Cannot safely preview a quoted file path in this commit.")
  }
  for (path in added) {
    candidate <- path
    while (candidate != "." && !file.exists(file.path(root, candidate))) {
      candidate <- dirname(candidate)
    }
    if (candidate == ".") {
      next
    }
    if (dir.exists(file.path(root, candidate)) && candidate != path) {
      next
    }
    tracked <- git_cli(
      c("--literal-pathspecs", "ls-files", "--", candidate),
      root
    )
    if (trimws(tracked$stdout) != candidate) {
      cli::cli_abort(
        "Move {.path {candidate}} aside first. The cherry-pick could overwrite local files."
      )
    }
  }
}

cherry_revision <- function(revision, root) {
  if (
    !rlang::is_string(revision) ||
      !nzchar(revision) ||
      startsWith(revision, "-")
  ) {
    cli::cli_abort("Supply one branch, tag or commit ID.")
  }
  args <- c(
    "rev-parse",
    "--verify",
    "--end-of-options",
    paste0(revision, "^{commit}")
  )
  result <- git_cli(args, root, ok_fail = TRUE)
  if (result$status != 0) {
    cli::cli_abort(
      "Cannot resolve {.val {revision}} to one commit. Check {.code git.history()}."
    )
  }
  trimws(result$stdout)
}
