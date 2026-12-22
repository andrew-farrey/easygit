#' Compare patches and copy commits between branches
#'
#' Use `git.cherry()` to see which changes on `head` have already reached
#' `upstream`, even under different commit IDs. Use `git.cherry_pick()` to
#' apply selected changes to the branch you currently have checked out.
#'
#' @param upstream Branch, tag or commit to compare against. Defaults to the
#'   current branch's configured upstream. Supply a name such as `"main"` if
#'   the branch has no upstream.
#' @param head Source branch or commit. Defaults to the current checkout.
#' @param limit Optional lower boundary on the source history. Excludes that
#'   commit and its ancestors from the candidates.
#' @param commit Character vector of full or abbreviated commit IDs, branches,
#'   tags, revisions such as `"feature~1"`, or two-dot ranges. A branch name
#'   selects only its tip. Entries are applied in the order supplied.
#' @param confirm Ask before applying the sequence or skipping a commit.
#'   Scripts must explicitly set this to `FALSE` after reviewing the selection.
#' @param repo Path inside the local repository.
#' @param mainline For a single merge commit, the positive whole number of
#'   the parent to use as the baseline. See [git.parents()]. Leave this
#'   `NULL` for ordinary commits.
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
#' ## Choosing commits
#' * `c("feature~2", "feature")` copies two commits and omits the one between
#'   them. List prerequisites first. Easygit does not reorder your vector.
#' * `"A..B"` selects commits reachable from B except A and its ancestors.
#'   Git expands each range in reverse topological order, parents first.
#'   On a linear branch this starts just after A and ends at B.
#' * `"A^..B"` includes A on a linear branch if A has a parent. For a root
#'   commit, use its ID explicitly. `"feature~3..feature"` selects the last
#'   three commits on a linear branch.
#' * `c("fix", "main..feature")` inserts the range after the tip of fix.
#'   All names are resolved before the first pick, including `HEAD`.
#'
#' Both endpoints are required. An empty range, three-dot range, unknown
#' revision, repeated ID (including overlapping ranges) or merge in a range or vector
#' stops the whole request before any commit is applied. Two different IDs
#' can still carry equivalent changes. Check [git.cherry()] for these.
#'
#' ## Copying a merge
#' Supply one merge ID directly. For a merge M with parents A and B,
#' `mainline = 1` replays the changes from A to M, while `mainline = 2`
#' replays the changes from B to M. The result is one ordinary commit,
#' including any conflict resolutions in that difference. The original
#' branches and their ancestry stay separate.
#'
#' For two parents, an interactive session offers a choice when `mainline`
#' is omitted. Press Enter to cancel. Scripts and calls with
#' `confirm = FALSE` must supply the number. A merge with more than two
#' parents requires an explicit number and double confirmation interactively.
#' Review the parent-specific preview before accepting. For example,
#' `git.cherry_pick("M", mainline = 1)` corresponds to `git cherry-pick -m 1 M`.
#'
#' ## Applying changes
#' Switch to the destination with [git.switch()] and save or stash tracked
#' edits first. Move untracked files (including ignored files) out of the
#' way if the patch adds a file at the same path. The preview shows the
#' destination and file statistics for every commit. Confirm once for the
#' entire sequence. Each successful pick creates a separate local commit.
#' Git keeps the original author and message and normally creates a new ID.
#' The source branch stays in place. Review [git.history()] and test the
#' result before using [git.push()].
#'
#' If Git stops, inspect [git.conflicts()]. Resolve the files with
#' [git.resolve()] or edit and stage them with [git.stage()], then call
#' [git.continue()] to finish that commit and resume the remaining picks.
#' Git can stop more than once. Avoid unrelated edits while paused.
#'
#' If the change is already present, Git may stop on an empty patch.
#' `git.cherry_skip()` discards the current attempt, including conflict edits,
#' keeps earlier successful picks and resumes the remaining sequence.
#' [git.abort()] instead restores the starting point of the entire active
#' sequence, undoing earlier picks in this call. After the sequence finishes,
#' review [git.history()] and use [git.revert()] to reverse published changes.
#'
#' @return `git.cherry()` invisibly returns a tibble with character columns
#'   `sign`, `commit` (full ID), `subject` and a logical `equivalent` column.
#'   `git.cherry_pick()` and `git.cherry_skip()` invisibly return `TRUE` when
#'   the sequence finishes and `FALSE` when Git pauses for your attention.
#' @family branching
#' @examples
#' if (nzchar(Sys.which("git"))) {
#'   repo <- git.sandbox()
#'   git.branch_new("feature", repo = repo)
#'   writeLines("rate <- cases / population", file.path(repo, "rate.R"))
#'   git.commit("Correct the denominator", repo = repo)
#'   writeLines("units <- 'per person'", file.path(repo, "units.R"))
#'   git.commit("Document rate units", repo = repo)
#'   git.switch("main", repo = repo)
#'   changes <- git.cherry("main", "feature", repo = repo)
#'   git.cherry_pick(changes$commit, confirm = FALSE, repo = repo)
#'   # Equivalently, before either pick, use the range "main..feature".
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
git.cherry_pick <- function(
  commit,
  confirm = TRUE,
  repo = ".",
  mainline = NULL
) {
  if (
    !is.null(mainline) &&
      (!is.numeric(mainline) ||
        length(mainline) != 1L ||
        !is.finite(mainline) ||
        mainline < 1 ||
        mainline != floor(mainline))
  ) {
    cli::cli_abort("{.arg mainline} must be one positive whole parent number.")
  }
  root <- repo_root(repo)
  check_nothing_pending(root, "cherry-pick")
  branch <- trimws(git_cli(c("branch", "--show-current"), root)$stdout)
  if (!nzchar(branch)) {
    cli::cli_abort(
      "Switch to a destination branch with {.code git.switch()} first."
    )
  }
  start <- cherry_revision("HEAD", root)
  if (
    !is.character(commit) ||
      !length(commit) ||
      anyNA(commit) ||
      !all(nzchar(trimws(commit)))
  ) {
    cli::cli_abort(
      "Supply at least one commit or two-dot range, with no missing or blank entries."
    )
  }
  ids <- unlist(
    lapply(commit, cherry_selection, root = root),
    use.names = FALSE
  )
  duplicate <- anyDuplicated(ids)
  if (duplicate > 0L) {
    cli::cli_abort(
      "Commit {short_id(ids[[duplicate]])} appears more than once. Remove duplicates or overlapping ranges."
    )
  }
  # Feed the same resolved IDs to each Git command, even for lists longer
  # than the operating system's command line limit.
  plan <- withr::local_tempfile(lines = ids)
  merges <- git_cli(
    c("rev-list", "--no-walk=unsorted", "--merges", "--stdin"),
    root,
    stdin = plan
  )$stdout
  merge <- nzchar(merges)
  if (merge && (length(commit) != 1L || grepl("..", commit, fixed = TRUE))) {
    cli::cli_abort(
      "The selection includes merge commit {short_id(merges)}. Pick it separately by ID with {.arg mainline}."
    )
  }
  if (!merge && !is.null(mainline)) {
    cli::cli_abort("{.arg mainline} applies only to a single merge commit.")
  }
  check_identity(root)
  comparison <- character()
  args <- c("--no-edit", "--stdin")
  level <- 1L
  if (merge) {
    parents <- git.parents(ids, repo = root)
    n <- nrow(parents)
    if (is.null(mainline)) {
      if (n != 2L || !is_interactive() || isFALSE(confirm)) {
        cli::cli_abort(
          "Supply {.arg mainline} explicitly. Choose a parent from 1 to {n} using {.code git.parents()}."
        )
      }
      answer <- trimws(read_answer(
        "Baseline parent (1 or 2, Enter to cancel): "
      ))
      if (answer %in% c("", "0")) {
        cancel()
      }
      mainline <- match(answer, c("1", "2"))
    }
    if (!mainline %in% parents$parent) {
      cli::cli_abort(
        "{.arg mainline} must be one whole parent number from 1 to {n}."
      )
    }
    if (n > 2L) {
      if (isFALSE(confirm) || !is_interactive()) {
        cli::cli_abort(
          "A merge with {n} parents requires double confirmation in an interactive session."
        )
      }
      level <- 2L
    }
    mainline <- as.integer(mainline)
    comparison <- c(parents$commit[[mainline]], ids)
    args <- c("--no-edit", "-m", as.character(mainline), ids)
    cli::cli_alert_info(
      "Baseline parent {mainline} ({short_id(comparison[[1]])}). This creates one ordinary commit without recreating the merge."
    )
  }
  check_cherry_paths(root, plan, comparison)
  preview <- if (merge) {
    git_cli(c("diff", "--stat", "--find-renames", comparison, "--"), root)
  } else {
    git_cli(
      c("show", "--no-walk=unsorted", "--stat", "--format=%h %s", "--stdin"),
      root,
      stdin = plan
    )
  }
  count <- length(ids)
  cli::cli_h2("Cherry-pick {count} commit{?s} onto {branch}")
  cli::cat_line(trimws(preview$stdout))
  confirm_action(
    what = paste(
      "apply",
      ngettext(count, "one commit", paste(count, "commits")),
      "to",
      branch,
      "and commit locally"
    ),
    confirm = confirm,
    level = level
  )
  if (!isFALSE(confirm)) {
    current <- trimws(git_cli(c("branch", "--show-current"), root)$stdout)
    if (current != branch || cherry_revision("HEAD", root) != start) {
      cli::cli_abort(
        "The destination changed during review. Run {.code git.cherry_pick()} again."
      )
    }
    check_nothing_pending(root, "cherry-pick")
    check_cherry_paths(root, plan, comparison)
  }
  run_cherry_pick(root, args, if (!merge) plan)
}

cherry_selection <- function(selection, root) {
  if (!grepl("..", selection, fixed = TRUE)) {
    return(cherry_revision(selection, root))
  }
  ends <- strsplit(selection, "..", fixed = TRUE)[[1]]
  if (
    length(ends) != 2L ||
      startsWith(selection, "..") ||
      endsWith(selection, "..") ||
      grepl("...", selection, fixed = TRUE)
  ) {
    cli::cli_abort(
      "Use a two-dot range with both endpoints, such as {.code main..feature}."
    )
  }
  base <- cherry_revision(ends[[1]], root)
  tip <- cherry_revision(ends[[2]], root)
  result <- git_cli(
    c("rev-list", "--topo-order", "--reverse", paste0(base, "..", tip)),
    root
  )
  if (!nzchar(result$stdout)) {
    cli::cli_abort(
      "Range {.val {selection}} selects no commits. Check the order of the endpoints."
    )
  }
  strsplit(result$stdout, "\n", fixed = TRUE)[[1]]
}

#' @rdname git.cherry
#' @export
git.cherry_skip <- function(confirm = TRUE, repo = ".") {
  root <- repo_root(repo)
  if (
    !identical(operation_in_progress(root), "cherry-pick") ||
      !file.exists(file.path(git_dir(root), "CHERRY_PICK_HEAD"))
  ) {
    cli::cli_abort("There is no paused cherry-pick to skip.")
  }
  current <- trimws(
    git_cli(c("show", "-s", "--format=%h %s", "CHERRY_PICK_HEAD"), root)$stdout
  )
  confirm_action(
    what = "skip the current commit, discard your conflict edits and continue with any remaining commits",
    details = current,
    confirm = confirm
  )
  run_cherry_pick(root, "--skip")
}

run_cherry_pick <- function(root, args, plan = NULL) {
  result <- git_cli(
    c("-c", "rerere.enabled=false", "cherry-pick", args),
    root,
    stdin = plan,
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
        "Check {.code git.status()}. For an empty patch use {.code git.cherry_skip()}, or cancel the whole sequence with {.code git.abort()}."
      )
      return(invisible(FALSE))
    }
    cli::cli_abort("Could not finish the cherry-pick. {reason}")
  }
  cli::cli_alert_success(
    "Cherry-pick finished locally. Review {.code git.history()} before sharing with {.code git.push()}."
  )
  invisible(TRUE)
}

# Git can replace ignored files without warning. Treat renames as additions
# at the destination and check the parent directories for file collisions.
check_cherry_paths <- function(root, plan, comparison) {
  args <- c(
    "diff-tree",
    "--root",
    "-r",
    "--no-commit-id",
    "--no-renames",
    "--diff-filter=A",
    "--name-only",
    if (length(comparison)) comparison else "--stdin"
  )
  added <- strsplit(
    git_cli(args, root, stdin = if (!length(comparison)) plan)$stdout,
    "\n",
    fixed = TRUE
  )[[1]]
  if (any(startsWith(added, '"'))) {
    cli::cli_abort("Cannot safely preview a quoted file path in this commit.")
  }
  for (path in unique(added)) {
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
    "-c",
    "core.warnAmbiguousRefs=true",
    "rev-parse",
    "--verify",
    "--end-of-options",
    paste0(revision, "^{commit}")
  )
  result <- git_cli(args, root, ok_fail = TRUE)
  if (result$status != 0 || nzchar(result$stderr)) {
    cli::cli_abort(
      "Cannot resolve {.val {revision}} unambiguously to one commit. Use a full commit ID or qualified reference."
    )
  }
  trimws(result$stdout)
}
