#' Take things back: undo, revert and reset
#'
#' Git rarely loses anything, so almost every mistake can be taken back. These
#' commands are the safety net.
#'
#' * `git.undo()` takes back the last thing you did to your branch: a commit, a
#'   pull, a merge or a rebase. It is the one to try first. It shows you what it
#'   will do and asks before doing it.
#' * `git.revert()` makes a *new* commit that cancels out an earlier one. The
#'   earlier commit stays in the history, so this is the safe way to take back
#'   work that has already been pushed and shared.
#' * `git.reset()` moves your branch back to an earlier commit. It is the
#'   sharp tool: `mode = "hard"` also throws away the files' changes, so it asks
#'   twice.
#' * `git.reflog()` lists where your branch has been recently, newest first. It
#'   is the full record `git.undo()` works from, and it lets you find work that
#'   seems to have vanished.
#'
#' @section What can be undone, and what cannot:
#' `git.undo()` only takes back steps that exist on *your computer*. If the step
#' is already on the remote (you pushed it), undoing it here would leave your
#' copy disagreeing with everyone else's, so easygit declines and points you to
#' `git.revert()` instead. It also stops if you have uncommitted edits that
#' undoing could overwrite: save them with [git.commit()] or shelve them with
#' [git.stash()] first.
#'
#' Nothing is deleted. Git keeps the commits you moved past for about three
#' months, and `git.reflog()` lists them. After undoing a pull, merge or rebase,
#' running `git.undo()` again redoes it. After undoing a commit, its changes are
#' waiting in your working folder: commit them again with [git.commit()].
#'
#' Switching branches is not undone here. Go back with [git.switch()].
#' Edits you never committed cannot be recovered by any of these; see
#' [git.discard()].
#'
#' @param commit The commit to cancel out: a commit id from [git.history()], or
#'   `"HEAD"` (the default) for the latest one.
#' @param to Where to move the branch: a commit id from [git.history()], a branch
#'   name, or a position such as `"HEAD~1"` (one commit back) or `"HEAD~3"`.
#' @param mode What to do with the changes in the commits you move past:
#'   `"soft"` (the default) keeps them, staged and ready to commit again;
#'   `"mixed"` keeps the edits but unstages them; `"hard"` throws them away.
#' @param n How many entries to show.
#' @param confirm Set to `FALSE` to skip confirmation questions (scripts).
#' @param repo Path to the repository.
#'
#' @return `git.undo()`, `git.revert()` and `git.reset()` invisibly return
#'   `TRUE` when they changed something and `FALSE` when they did nothing.
#'   `git.reflog()` returns a tibble with columns `step`, `commit`, `when`,
#'   `action` and `detail`.
#' @family undo
#' @export
#' @examples
#' repo <- git.sandbox()
#' writeLines("x <- 1", file.path(repo, "analysis.R"))
#' git.commit("Add analysis", repo = repo)
#'
#' # Oops, that was the wrong file. Take the commit back (the file stays):
#' git.undo(confirm = FALSE, repo = repo)
#' git.status(repo = repo)
#'
#' # See where the branch has been:
#' git.reflog(repo = repo)
git.undo <- function(confirm = TRUE, repo = ".") {
  root <- repo_root(repo)
  info <- repo_info(root)
  op <- operation_in_progress(root)
  if (!is.na(op)) {
    cli::cli_abort(c(
      "A {op} is half done, so there is no finished step to undo yet.",
      "i" = "To go back to how things were before it started, run {.code git.abort()}.",
      "i" = "To finish it, fix any conflicts and run {.code git.continue()}."
    ))
  }
  plan <- undo_plan(root)
  if (plan$kind == "none" || plan$kind == "initial") {
    cli::cli_alert_info(
      "Nothing to undo: there is no earlier state of this branch to go back to."
    )
    return(invisible(FALSE))
  }
  if (plan$kind == "switch") {
    previous <- sub("^checkout: moving from (.*) to .*$", "\\1", plan$message)
    cli::cli_alert_info(
      "Your last step was switching branches, which {.code git.undo()} does not take back."
    )
    cli::cli_alert_info("To go back, run {.code git.switch(\"{previous}\")}.")
    return(invisible(FALSE))
  }
  current <- gert::git_commit_id("HEAD", repo = root)
  if (identical(plan$to, current)) {
    cli::cli_alert_info(
      "Your last step did not change anything, so there is nothing to undo."
    )
    return(invisible(FALSE))
  }

  rewrites_own_work <- plan$kind %in%
    c("commit", "amend", "merge", "rebase", "rewrite", "revert", "cherry-pick")
  if (rewrites_own_work && is_pushed(root, info, current)) {
    cli::cli_abort(c(
      "That step is already on the remote ({.field {info$upstream}}), so undoing it here would leave your copy disagreeing with everyone else's.",
      "i" = "To take its changes back safely, add a new commit that cancels it out: {.code git.revert()}.",
      "i" = "Nothing was changed."
    ))
  }
  # git.reset() in soft or mixed mode leaves the files holding what the undo
  # target holds, so only the branch and index need to move back
  soft <- plan$kind %in% c("commit", "amend")
  files_kept <- FALSE
  if (plan$kind == "reset" && git_available()) {
    moved <- files_between(root, current, plan$to)
    files_kept <- length(moved) > 0 && all(disk_matches(root, plan$to, moved))
    if (!files_kept && !all(disk_matches(root, current, moved))) {
      cli::cli_abort(c(
        "You have uncommitted changes, and undoing this step would overwrite them.",
        "i" = "Save them with {.code git.commit()} or set them aside with {.code git.stash()}, then run {.code git.undo()} again."
      ))
    }
  }
  if (!soft && !files_kept && has_tracked_changes(root)) {
    cli::cli_abort(c(
      "You have uncommitted changes, and undoing this step would overwrite them.",
      "i" = "Save them with {.code git.commit()} or set them aside with {.code git.stash()}, then run {.code git.undo()} again."
    ))
  }

  lost <- commits_after(root, plan$to)
  target_msg <- tryCatch(
    first_line(gert::git_commit_info(plan$to, repo = root)$message),
    error = function(e) ""
  )
  what <- paste0(
    "undo your last step (you ",
    step_label(plan$kind),
    ", ",
    fmt_ago(plan$time),
    "): move ",
    if (is.na(info$branch)) "this branch" else info$branch,
    " back to ",
    short_id(plan$to),
    if (nzchar(target_msg)) paste0(" \"", target_msg, "\"")
  )
  details <- c(
    if (nrow(lost)) {
      paste0(
        short_id(lost$commit),
        " ",
        first_line(lost$message),
        " (leaves this branch)"
      )
    },
    if (soft) {
      "Its changes stay in your working folder, staged, ready to commit again."
    }
  )
  confirm_action(what = what, details = details, confirm = confirm)

  tryCatch(
    if (soft) {
      gert::git_reset_soft(plan$to, repo = root)
    } else if (files_kept) {
      gert::git_reset_mixed(plan$to, repo = root)
    } else {
      gert::git_reset_hard(plan$to, repo = root)
    },
    error = function(e) explain_error(e, "undo the last step")
  )
  cli::cli_alert_success(
    "Undone. {.field {info$branch}} is back at {.code {short_id(plan$to)}}."
  )
  if (soft) {
    cli::cli_alert_info(paste(
      "The changes from that commit are staged in your working folder.",
      "Commit them again with {.code git.commit()}, or look with {.code git.status()}."
    ))
  }
  if (!soft) {
    cli::cli_alert_info(
      "Changed your mind? Run {.code git.undo()} again to redo it. {.code git.reflog()} shows where the branch has been."
    )
  }
  invisible(TRUE)
}

#' @rdname git.undo
#' @export
git.revert <- function(commit = "HEAD", confirm = TRUE, repo = ".") {
  root <- repo_root(repo)
  check_nothing_pending(root, "revert")
  id <- tryCatch(
    gert::git_commit_id(commit, repo = root),
    error = function(e) {
      cli::cli_abort(c(
        "{.val {commit}} is not a commit easygit can find.",
        "i" = "Copy an id from {.code git.history()}."
      ))
    }
  )
  ci <- gert::git_commit_info(id, repo = root)
  if (length(ci$parents) > 1) {
    cli::cli_abort(c(
      "{.code {short_id(id)}} is a merge commit, which easygit cannot revert in one step.",
      "i" = "If it has not been pushed, {.code git.undo()} takes it back. Otherwise revert the individual commits it brought in."
    ))
  }
  if (length(ci$parents) == 0) {
    cli::cli_abort(
      "{.code {short_id(id)}} is the very first commit, so there is nothing before it to go back to."
    )
  }
  check_identity(root)
  confirm_action(
    what = paste0(
      "add a new commit that cancels out ",
      short_id(id),
      " \"",
      first_line(ci$message),
      "\". The original stays in the history, so this is safe to share"
    ),
    confirm = confirm
  )
  res <- tryCatch(
    gert::git_revert(id, commit = TRUE, repo = root),
    error = function(e) e
  )
  if (inherits(res, "error")) {
    if (!grepl("conflict", conditionMessage(res), ignore.case = TRUE)) {
      explain_error(res, "revert that commit")
    }
    cli::cli_alert_warning(
      "Later commits changed the same lines, so the revert needs your help."
    )
    if (!git_available()) {
      cli::cli_abort(c(
        "Stepping through the conflicts needs the {.code git} program, which was not found.",
        "i" = "Nothing was changed."
      ))
    }
    git_cli(c("revert", "--no-edit", id), root, ok_fail = TRUE)
    conflicts <- conflict_table(root)
    if (nrow(conflicts) > 0) {
      report_conflicts(conflicts, kind = "revert")
      return(invisible(FALSE))
    }
  }
  cli::cli_alert_success(
    "Added a commit that cancels out {.code {short_id(id)}}."
  )
  cli::cli_alert_info(
    "It is saved on your computer only. Run {.code git.push()} to share it."
  )
  invisible(TRUE)
}

#' @rdname git.undo
#' @export
git.reset <- function(
  to,
  mode = c("soft", "mixed", "hard"),
  confirm = TRUE,
  repo = "."
) {
  mode <- rlang::arg_match(mode)
  root <- repo_root(repo)
  info <- repo_info(root)
  if (missing(to)) {
    to <- NULL
  }
  if (!is.character(to) || length(to) != 1 || !nzchar(to)) {
    cli::cli_abort(c(
      "Say where to move the branch, e.g. {.code git.reset(\"HEAD~1\")}.",
      "i" = "{.code HEAD~1} means one commit back. Commit ids are in {.code git.history()}."
    ))
  }
  op <- operation_in_progress(root)
  if (!is.na(op)) {
    cli::cli_abort(c(
      "A {op} is half done. Finish it with {.code git.continue()} or back out with {.code git.abort()} first."
    ))
  }
  target <- tryCatch(
    gert::git_commit_id(to, repo = root),
    error = function(e) {
      cli::cli_abort(c(
        "{.val {to}} is not a commit easygit can find.",
        "i" = "Try {.code \"HEAD~1\"}, a branch name, or an id from {.code git.history()}."
      ))
    }
  )
  current <- gert::git_commit_id("HEAD", repo = root)
  lost <- commits_after(root, target)
  published <- if (nrow(lost)) {
    vapply(lost$commit, function(id) is_pushed(root, info, id), logical(1))
  } else {
    logical()
  }
  dirty <- has_tracked_changes(root)

  if (identical(target, current) && mode != "hard") {
    cli::cli_alert_info("The branch is already there. Nothing to do.")
    return(invisible(FALSE))
  }
  what <- paste0(
    "move ",
    if (is.na(info$branch)) "this branch" else info$branch,
    " back to ",
    short_id(target),
    switch(
      mode,
      soft = ". The changes in the commits you move past stay staged",
      mixed = ". The changes in the commits you move past stay in your files but are unstaged",
      hard = ", and THROW AWAY the file changes in the commits you move past"
    ),
    if (mode == "hard" && dirty) ", along with your uncommitted edits"
  )
  details <- c(
    if (nrow(lost)) {
      paste0(
        short_id(lost$commit),
        " ",
        first_line(lost$message),
        ifelse(published, " (already on the remote)", "")
      )
    },
    if (any(published)) {
      "The remote keeps the commits marked above, so you would have to force-push to make it match."
    }
  )
  confirm_action(
    what = what,
    details = details,
    level = if (mode == "hard") 2L else 1L,
    confirm = confirm
  )
  tryCatch(
    switch(
      mode,
      soft = gert::git_reset_soft(target, repo = root),
      mixed = gert::git_reset_mixed(target, repo = root),
      hard = gert::git_reset_hard(target, repo = root)
    ),
    error = function(e) explain_error(e, "move the branch")
  )
  cli::cli_alert_success("The branch is now at {.code {short_id(target)}}.")
  cli::cli_alert_info(
    "The commits you moved past are not deleted. {.code git.undo()} puts things back; {.code git.reflog()} lists them."
  )
  invisible(TRUE)
}

#' @rdname git.undo
#' @export
git.reflog <- function(n = 15, repo = ".") {
  root <- repo_root(repo)
  e <- reflog_entries(root)
  if (nrow(e) == 0) {
    cli::cli_alert_info("No history of branch movements yet.")
    return(invisible(tibble::tibble(
      step = integer(),
      commit = character(),
      when = as.POSIXct(character()),
      action = character(),
      detail = character()
    )))
  }
  e <- e[rev(seq_len(nrow(e))), , drop = FALSE]
  e <- utils::head(e, n)
  kinds <- vapply(
    seq_len(nrow(e)),
    function(i) step_kind(root, e$old[i], e$new[i], e$message[i]),
    character(1)
  )
  out <- tibble::tibble(
    step = seq_len(nrow(e)) - 1L,
    commit = e$new,
    when = e$time,
    action = unname(step_label(kinds)),
    detail = gsub(
      "([0-9a-f]{7})[0-9a-f]{33}",
      "\\1",
      sub("^[^:]*: ?", "", e$message)
    )
  )
  # A rebase writes a line per commit it replays; show the whole run once (the
  # newest line). `step` keeps the true HEAD@{n} number.
  run_continues <- kinds == "rebase" &
    c(FALSE, utils::head(kinds == "rebase", -1))
  out <- out[!run_continues, , drop = FALSE]
  structure(out, class = c("easygit_reflog", class(out)))
}

#' @export
print.easygit_reflog <- function(x, ...) {
  cli::cat_line(cli::style_bold("Where your branch has been (newest first):"))
  for (i in seq_len(nrow(x))) {
    cli::cat_line(
      format(paste0("HEAD@{", x$step[i], "}"), width = 9),
      " ",
      cli::col_silver(short_id(x$commit[i])),
      " ",
      format(fmt_ago(x$when[i]), width = 11),
      " ",
      x$action[i],
      if (nzchar(x$detail[i])) cli::col_silver(paste0(": ", x$detail[i]))
    )
  }
  cli::cat_line(cli::col_silver(
    "Move back to any of these with git.reset(\"HEAD@{n}\"). git.undo() steps back one."
  ))
  invisible(x)
}

# Helpers ----------------------------------------------------------------------

# Git keeps a log of every move of HEAD (`.git/logs/HEAD`); each line reads
# "<old id> <new id> <who> <time> <zone><TAB><message>". Newest entry last.
# libgit2 sometimes writes no message, so the message may be empty.
reflog_entries <- function(root) {
  path <- file.path(git_dir(root), "logs", "HEAD")
  empty <- tibble::tibble(
    old = character(),
    new = character(),
    time = as.POSIXct(character()),
    message = character()
  )
  if (!file.exists(path)) {
    return(empty)
  }
  lines <- readLines(path, warn = FALSE, encoding = "UTF-8")
  lines <- lines[nzchar(lines)]
  if (!length(lines)) {
    return(empty)
  }
  parts <- strsplit(lines, "\t", fixed = TRUE)
  head <- vapply(parts, function(p) p[1], character(1))
  msg <- vapply(
    parts,
    function(p) if (length(p) > 1) paste(p[-1], collapse = "\t") else "",
    character(1)
  )
  stamp <- suppressWarnings(as.numeric(sub(
    "^.* ([0-9]+) [+-][0-9]{4}$",
    "\\1",
    head
  )))
  tibble::tibble(
    old = substr(head, 1, 40),
    new = substr(head, 42, 81),
    time = as.POSIXct(stamp, origin = "1970-01-01", tz = "UTC"),
    message = msg
  )
}

# What kind of step produced this reflog entry?
step_kind <- function(root, old, new, message) {
  if (startsWith(message, "checkout")) {
    return("switch")
  }
  if (
    startsWith(message, "commit (initial)") || identical(old, strrep("0", 40))
  ) {
    return("initial")
  }
  if (startsWith(message, "commit (amend)")) {
    return("amend")
  }
  if (startsWith(message, "commit (merge)")) {
    return("merge")
  }
  if (startsWith(message, "commit")) {
    return("commit")
  }
  if (startsWith(message, "rebase")) {
    return("rebase")
  }
  if (startsWith(message, "reset")) {
    return("reset")
  }
  if (startsWith(message, "revert")) {
    return("revert")
  }
  if (startsWith(message, "cherry-pick")) {
    return("cherry-pick")
  }
  # "merge ...", "pull ..." or no message at all (libgit2): decide from the shape
  forward <- isTRUE(tryCatch(
    gert::git_commit_descendant_of(ancestor = old, ref = new, repo = root),
    error = function(e) FALSE
  ))
  if (forward) {
    return("forward")
  }
  parents <- tryCatch(
    gert::git_commit_info(new, repo = root)$parents,
    error = function(e) character()
  )
  if (length(parents) > 1) "merge" else "rewrite"
}

step_label <- function(kind) {
  labels <- c(
    commit = "saved a commit",
    amend = "amended a commit",
    merge = "merged two lines of work",
    forward = "brought in new commits (fast-forward)",
    rebase = "replayed commits (rebase)",
    rewrite = "replayed commits (rebase)",
    reset = "moved the branch (reset)",
    revert = "reverted a commit",
    `cherry-pick` = "copied a commit",
    switch = "switched branches",
    initial = "made the first commit",
    none = "did nothing"
  )
  out <- labels[kind]
  out[is.na(out)] <- kind[is.na(out)]
  out
}

# Work out how to take back the most recent step: where to go back to, and what
# kind of step it was. A rebase writes many log lines, so they are treated as
# one step that began at the first of them.
undo_plan <- function(root) {
  e <- reflog_entries(root)
  if (nrow(e) == 0) {
    return(list(kind = "none"))
  }
  i <- nrow(e)
  kind <- step_kind(root, e$old[i], e$new[i], e$message[i])
  start <- i
  if (kind == "rebase") {
    while (start > 1 && startsWith(e$message[start - 1], "rebase")) {
      start <- start - 1
    }
  }
  list(
    kind = kind,
    to = e$old[start],
    from = e$new[i],
    message = e$message[i],
    time = e$time[start]
  )
}

# Commits on the current branch that are not reachable from `id`.
commits_after <- function(root, id, cap = 200L) {
  mine <- tryCatch(gert::git_log(max = cap, repo = root), error = function(e) {
    NULL
  })
  if (is.null(mine)) {
    return(tibble::tibble(commit = character(), message = character()))
  }
  keep <- tryCatch(
    gert::git_log(ref = id, max = cap * 2L, repo = root)$commit,
    error = function(e) character()
  )
  mine[!mine$commit %in% keep, , drop = FALSE]
}

# Is this commit already on the branch's remote copy?
is_pushed <- function(root, info, id) {
  if (is.na(info$upstream)) {
    return(FALSE)
  }
  up <- tryCatch(
    gert::git_commit_id(info$upstream, repo = root),
    error = function(e) NA_character_
  )
  if (is.na(up)) {
    return(FALSE)
  }
  identical(up, id) ||
    isTRUE(tryCatch(
      gert::git_commit_descendant_of(ancestor = id, ref = up, repo = root),
      error = function(e) FALSE
    ))
}

files_between <- function(root, from, to) {
  out <- git_cli(
    c(
      "-c",
      "core.quotepath=off",
      "diff",
      "--name-only",
      "--no-renames",
      from,
      to
    ),
    root
  )
  files <- strsplit(out$stdout, "\r?\n")[[1]]
  files[nzchar(files)]
}

# For each file: is what is on disk exactly what `commit` holds (including not
# being there at all)?
disk_matches <- function(root, commit, files) {
  vapply(
    files,
    \(f) {
      blob <- git_cli(
        c("rev-parse", "--verify", "-q", paste0(commit, ":", f)),
        root,
        ok_fail = TRUE
      )
      there <- file.exists(file.path(root, f))
      if (blob$status != 0) {
        return(!there)
      }
      there &&
        identical(
          trimws(git_cli(c("hash-object", "--", f), root)$stdout),
          trimws(blob$stdout)
        )
    },
    logical(1),
    USE.NAMES = FALSE
  )
}
