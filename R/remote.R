#' Share and receive work: push, pull and fetch
#'
#' * `git.push()` uploads your local commits to the remote (GitHub, GitLab, ...).
#' * `git.pull()` downloads new commits from the remote and brings them in.
#' * `git.fetch()` only *looks*: it downloads information about new remote
#'   commits without changing any of your files.
#'
#' `git.pull()` is deliberately cautious. It only fast-forwards (adds the
#' remote's new commits on top of yours) unless the two of you have both moved
#' on, in which case it asks how to combine the work: a merge
#' (`merge = TRUE`) or a rebase (`rebase = TRUE`). It never resolves conflicts
#' for you.
#'
#' `git.push()` refuses to overwrite remote work. Forced pushes
#' (`force = TRUE`) rewrite shared history, so they require a double
#' confirmation.
#'
#' @section When the remote has changes you do not have:
#' The most common snag in shared work: someone (a teammate, a CI job, or you
#' on another computer) pushed to the branch after you last pulled, and you
#' have committed in the meantime. Your copy and the remote have *diverged*.
#' Git will not let you push, because that would throw their work away.
#'
#' `git.push()` and `git.commit_push()` deal with it on the spot. They show you
#' both sides (what is new on the remote, and what you have not pushed), ask
#' how to combine them, do it, and then push, all in one go:
#'
#' * **Merge** (the safe choice): keeps both histories and adds a merge commit.
#' * **Rebase** (the tidy choice): replays your unpushed commits on top of the
#'   remote's, so the history stays a straight line. Your commits get new ids,
#'   which is fine because nobody else has them yet.
#'
#' If the two sides changed the same lines, easygit stops and helps you fix the
#' conflict ([git.continue()]); nothing is lost, and [git.abort()] puts
#' everything back. To skip the question in a script, set `if_behind`.
#'
#' @param remote Name of the remote (usually `"origin"`). `NULL` uses the
#'   branch's own remote.
#' @param force Push even if it overwrites commits on the remote. Dangerous.
#'   easygit first lists the commits on the server that would be removed, asks
#'   twice, and refuses if anyone pushes to the branch before the push happens
#'   (the protection Git calls `--force-with-lease`).
#' @param merge For `git.pull()`: when your branch and the remote have both
#'   moved on, combine them with a merge commit.
#' @param rebase For `git.pull()`: when your branch and the remote have both
#'   moved on, replay your unpushed commits on top of the remote's instead.
#' @param stash For `git.pull()`: if you have uncommitted edits, set them aside
#'   first, pull, then put them back (see [git.stash()]). If they clash with the
#'   new commits, easygit tells you and keeps them safe on the stash shelf.
#' @param if_behind For `git.push()`: what to do when the remote has commits
#'   you do not have. `"ask"` (the default) shows both sides and asks;
#'   `"merge"` and `"rebase"` combine them without asking (a rebase still
#'   confirms unless `confirm = FALSE`); `"stop"` refuses, as older versions
#'   did. When nobody is there to answer, `"ask"` behaves like `"stop"`.
#' @param confirm Set to `FALSE` to skip confirmation questions (scripts).
#' @param repo Path to the repository.
#'
#' @return `git.push()` and `git.pull()` invisibly return `TRUE` when something
#'   was transferred and `FALSE` when there was nothing to do (or, for
#'   `git.pull()`, when it stopped to ask you to choose, or conflicts need your
#'   attention). `git.fetch()` invisibly returns the number of new commits
#'   waiting on the remote.
#' @family collaboration
#' @seealso [git.merge()] and [git.rebase()] for combining branches, and
#'   [git.undo()] to take back a pull or push-time merge you regret.
#' @export
#' @examples
#' # A sandbox with a local "remote" so we can practice safely
#' repo <- git.sandbox(remote = TRUE)
#' writeLines("x <- 1", file.path(repo, "analysis.R"))
#' git.commit("Add analysis", repo = repo)
#' git.push(repo = repo)
#' git.pull(repo = repo)
git.push <- function(
  remote = NULL,
  force = FALSE,
  confirm = TRUE,
  if_behind = c("ask", "merge", "rebase", "stop"),
  repo = "."
) {
  if_behind <- rlang::arg_match(if_behind)
  root <- repo_root(repo)
  info <- repo_info(root)
  if (is.na(info$branch)) {
    cli::cli_abort(c(
      "There is nothing to push yet: no commits.",
      "i" = "Save your work first with {.code git.commit(\"First commit\")}."
    ))
  }
  remotes <- gert::git_remote_list(repo = root)
  if (nrow(remotes) == 0) {
    cli::cli_abort(c(
      "This repository has no remote, so there is nowhere to push.",
      "i" = "Add one with {.code git.remote_add(\"https://github.com/<you>/<repo>.git\")}."
    ))
  }
  target <- remote %||% default_remote(info, remotes)

  # Pushing to a remote other than the branch's own (say, a second server) is
  # a first-time publish there, whatever the branch follows elsewhere.
  has_upstream <- !is.na(info$upstream) && identical(info$remote, target)
  if (has_upstream) {
    fetch_quietly(root, target)
    ab <- ahead_behind(root)
    if (!is.na(ab[["behind"]]) && ab[["behind"]] > 0 && !force) {
      if (is.na(ab[["ahead"]]) || ab[["ahead"]] == 0) {
        cli::cli_abort(c(
          "The remote has {ab[['behind']]} commit{?s} you don't have yet, and you have nothing new to push.",
          "i" = "{cli::qty(ab[['behind']])}Run {.code git.pull()} to bring {?it/them} in."
        ))
      }
      how <- if_behind
      if (how == "ask") {
        how <- if (is_interactive()) {
          show_divergence(root, info, ab)
          choose_how_to_combine(ab)
        } else {
          "stop"
        }
      }
      if (how == "stop") {
        cli::cli_abort(c(
          "The remote has {ab[['behind']]} commit{?s} you don't have yet, so pushing would overwrite them.",
          "i" = "Run {.code git.pull()} first, then {.code git.push()} again.",
          "i" = "Or let easygit combine them for you: {.code git.push(if_behind = \"rebase\")} or {.code git.push(if_behind = \"merge\")}."
        ))
      }
      if (how == "wait") {
        cli::cli_alert_info(
          "Nothing was changed. Look first with {.code git.history()}, then run {.code git.push()} again."
        )
        return(invisible(FALSE))
      }
      outcome <- integrate_upstream(root, info, how, confirm)
      if (outcome == "conflict") {
        cli::cli_alert_info(
          "Your push is waiting. Once the conflicts are sorted out and {.code git.continue()} has finished, run {.code git.push()}."
        )
        return(invisible(FALSE))
      }
      info <- repo_info(root)
      ab <- ahead_behind(root)
    }
    if (!is.na(ab[["ahead"]]) && ab[["ahead"]] == 0 && !force) {
      cli::cli_alert_success(
        "Nothing to push. The remote already has all your commits."
      )
      return(invisible(FALSE))
    }
    n_ahead <- ab[["ahead"]]
    pending <- gert::git_log(max = max(n_ahead, 1L), repo = root)
    cli::cli_alert_info(
      "Pushing {n_ahead} commit{?s} to {.field {target}/{info$branch}}:"
    )
    cli::cat_bullet(paste(
      short_id(pending$commit),
      first_line(pending$message)
    )[seq_len(min(n_ahead, 10L))])
  } else {
    cli::cli_alert_info(
      "Publishing branch {.field {info$branch}} to {.field {target}} for the first time."
    )
  }

  if (isTRUE(force)) {
    # Record what the server holds now, show which of its commits the push
    # would remove, and refuse below if it changes before the push happens
    # (the same protection as Git's `--force-with-lease`).
    lease <- force_push_lease(root, target, info$branch)
    confirm_action(
      what = paste0(
        "overwrite the history of ",
        target,
        "/",
        info$branch,
        " (a force push)"
      ),
      details = force_push_details(lease),
      level = 2L,
      confirm = confirm
    )
    check_force_push_lease(root, target, info$branch, lease)
    push_with_lease(
      root,
      target,
      info$branch,
      lease$sha,
      set_upstream = is.na(info$upstream)
    )
  } else {
    tryCatch(
      gert_push(
        remote = target,
        force = FALSE,
        verbose = FALSE,
        repo = root,
        set_upstream = if (has_upstream) NULL else is.na(info$upstream)
      ),
      error = function(e) explain_error(e, "push to the remote")
    )
  }
  cli::cli_alert_success(
    "Pushed to {.field {target}/{info$branch}}. Your commits are now shared."
  )
  invisible(TRUE)
}

#' @rdname git.push
#' @export
git.fetch <- function(remote = NULL, repo = ".") {
  root <- repo_root(repo)
  info <- repo_info(root)
  remotes <- gert::git_remote_list(repo = root)
  if (nrow(remotes) == 0) {
    cli::cli_abort(c(
      "This repository has no remote to check.",
      "i" = "Add one with {.code git.remote_add(\"<url>\")}."
    ))
  }
  target <- remote %||% default_remote(info, remotes)
  tryCatch(
    gert_fetch(remote = target, verbose = FALSE, repo = root),
    error = function(e) explain_error(e, "check the remote for updates")
  )
  other <- if (!is.null(remote) && !is.na(info$upstream)) {
    on_remote_named(info, remote)$upstream_ref
  }
  behind <- ahead_behind(root, other)[["behind"]]
  if (is.na(behind) || behind == 0) {
    cli::cli_alert_success(
      "Checked {.field {target}}. Nothing new for this branch."
    )
    behind <- 0L
  } else {
    cli::cli_alert_info(
      "{behind} new commit{?s} waiting on {.field {target}}. Run {.code git.pull()} to bring {?it/them} in."
    )
  }
  invisible(behind)
}

# `info` as if the branch followed the same-named branch on `remote`
on_remote_named <- function(info, remote) {
  branch <- substring(info$upstream, nchar(info$remote) + 2L)
  info$remote <- remote
  info$upstream <- paste0(remote, "/", branch)
  info$upstream_ref <- paste0("refs/remotes/", info$upstream)
  info
}

#' @rdname git.push
#' @export
git.pull <- function(
  merge = FALSE,
  rebase = FALSE,
  remote = NULL,
  confirm = TRUE,
  stash = FALSE,
  repo = "."
) {
  if (isTRUE(merge) && isTRUE(rebase)) {
    cli::cli_abort(
      "Choose one: {.code merge = TRUE} or {.code rebase = TRUE}, not both."
    )
  }
  root <- repo_root(repo)
  info <- repo_info(root)
  if (is.na(info$branch)) {
    cli::cli_abort(
      "There are no commits here yet, so there is nothing to pull into."
    )
  }
  if (is.na(info$upstream)) {
    cli::cli_abort(c(
      "Branch {.field {info$branch}} is not linked to a remote branch yet.",
      "i" = "Publish it first with {.code git.push()}."
    ))
  }
  target <- remote %||% info$remote
  # Naming a remote means its copy of this branch, not the one you follow
  if (!identical(target, info$remote)) {
    info <- on_remote_named(info, target)
  }
  tryCatch(
    gert_fetch(remote = target, verbose = FALSE, repo = root),
    error = function(e) explain_error(e, "check the remote for updates")
  )
  if (is.na(ref_id(root, info$upstream_ref))) {
    cli::cli_abort(
      "{.field {target}} has no copy of this branch, so there is nothing to pull from it."
    )
  }
  ab <- ahead_behind(root, info$upstream_ref)
  ahead <- ab[["ahead"]]
  behind <- ab[["behind"]]

  if (is.na(behind) || behind == 0) {
    cli::cli_alert_success("Already up to date.")
    if (!is.na(ahead) && ahead > 0) {
      cli::cli_alert_info(
        "You have {ahead} local commit{?s} not pushed yet. Run {.code git.push()}."
      )
    }
    return(invisible(FALSE))
  }

  if (has_tracked_changes(root)) {
    if (!isTRUE(stash)) {
      cli::cli_abort(c(
        "You have uncommitted changes, and {behind} new commit{?s} {?is/are} waiting on the remote.",
        "i" = "Save yours first with {.code git.commit()}, or set them aside with {.code git.stash()}, then pull again.",
        "i" = "Or let easygit do the shelving for you: {.code git.pull(stash = TRUE)}."
      ))
    }
    check_identity(root)
    gert::git_stash_save(message = "easygit: before pull", repo = root)
    cli::cli_alert_info("Set your uncommitted edits aside while pulling.")
    on.exit(restore_stash(root), add = TRUE)
  }

  if (ahead > 0 && !merge && !rebase) {
    if (is_interactive()) {
      show_divergence(root, info, ab)
      how <- choose_how_to_combine(ab)
      if (how == "wait") {
        cli::cli_alert_info("Nothing was changed.")
        return(invisible(FALSE))
      }
    } else {
      cli::cli_alert_warning(
        "Your branch and the remote have both moved on ({ahead} local, {behind} remote commit{?s}). easygit will not combine them silently."
      )
      cli::cli_bullets(c(
        "i" = "To combine them with a merge commit: {.code git.pull(merge = TRUE)}",
        "i" = "To replay your commits on top of the remote's: {.code git.pull(rebase = TRUE)}",
        "i" = "To see what is coming first: {.code git.history(branch = \"{info$upstream}\")}"
      ))
      return(invisible(FALSE))
    }
  } else {
    how <- if (rebase && ahead > 0) "rebase" else "merge"
  }

  outcome <- integrate_upstream(root, info, how, confirm = confirm)
  if (outcome == "conflict") {
    return(invisible(FALSE))
  }
  if (outcome == "nothing") {
    return(invisible(FALSE))
  }
  if (how == "rebase") {
    cli::cli_alert_success(
      "Pulled {behind} new commit{?s} from {.field {info$upstream}} and put your {ahead} on top."
    )
  } else if (ahead > 0) {
    cli::cli_alert_success(
      "Pulled {behind} new commit{?s} from {.field {info$upstream}} and merged them with your {ahead}."
    )
    cli::cli_alert_info(
      "The merge is saved on your computer only. Run {.code git.push()} to share it. Changed your mind? {.code git.undo()} moves your branch back to where it was before."
    )
  } else {
    cli::cli_alert_success(
      "Pulled {behind} new commit{?s} from {.field {info$upstream}}."
    )
  }
  invisible(TRUE)
}

# Bring the upstream branch's new commits into the current branch by merging or
# rebasing. Returns "done", "conflict" (stopped for the person to resolve) or
# "nothing".
integrate_upstream <- function(
  root,
  info,
  how,
  confirm = TRUE,
  call = rlang::caller_env()
) {
  check_nothing_pending(root, "merge or rebase", call = call)
  if (how == "rebase") {
    res <- rebase_onto(
      root,
      info,
      info$upstream,
      confirm = confirm,
      call = call
    )
    return(res$status)
  }
  tryCatch(
    gert::git_merge(info$upstream_ref, commit = TRUE, repo = root),
    error = function(e) explain_error(e, "bring in the remote's commits")
  )
  conflicts <- conflict_table(root)
  if (nrow(conflicts) > 0) {
    report_conflicts(conflicts, kind = "merge")
    return("conflict")
  }
  "done"
}

# Show both sides of a divergence: what is new on the remote and what is only
# on this computer.
show_divergence <- function(root, info, ab) {
  cli::cli_alert_warning(
    "Your copy and {.field {info$upstream}} have both changed since you last synced."
  )
  show <- function(title, commits, n) {
    cli::cat_line(cli::style_bold(title))
    shown <- utils::head(commits, 6)
    who <- if ("author" %in% names(shown)) {
      paste0(" (", sub(" <.*$", "", shown$author), ")")
    } else {
      ""
    }
    cli::cat_bullet(paste0(
      short_id(shown$commit),
      " ",
      first_line(shown$message),
      who
    ))
    if (n > nrow(shown)) {
      cli::cat_line("  ... and ", n - nrow(shown), " more")
    }
  }
  theirs <- tryCatch(
    gert::git_log(
      ref = info$upstream_ref,
      max = max(ab[["behind"]], 1L),
      repo = root
    ),
    error = function(e) NULL
  )
  mine <- tryCatch(
    gert::git_log(max = max(ab[["ahead"]], 1L), repo = root),
    error = function(e) NULL
  )
  if (!is.null(theirs)) {
    show(
      paste0("New on ", info$upstream, " (", ab[["behind"]], "):"),
      theirs,
      ab[["behind"]]
    )
  }
  if (!is.null(mine)) {
    show(
      paste0("Only on your computer (", ab[["ahead"]], "):"),
      mine,
      ab[["ahead"]]
    )
  }
  invisible()
}

# Ask which way to combine diverged work. Returns "merge", "rebase" or "wait".
choose_how_to_combine <- function(ab, call = rlang::caller_env()) {
  options <- c(
    "Merge: keep both histories and add one merge commit. The safest choice; nothing is rewritten.",
    paste0(
      "Rebase: replay your ",
      ab[["ahead"]],
      " unpushed commit",
      if (ab[["ahead"]] != 1) "s",
      " on top of theirs. A tidier, straight-line history; your commits get new ids (fine, nobody has them yet)."
    ),
    "Wait: change nothing for now, so I can look first."
  )
  i <- choose_option(
    "How should your work and theirs be combined?",
    options,
    call = call
  )
  c("merge", "rebase", "wait")[i]
}

# The branch's own remote if it has one, else "origin", else the first listed
# (Git lists remotes alphabetically, so "first" alone could be the wrong server).
default_remote <- function(info, remotes) {
  if (!is.na(info$remote)) {
    return(info$remote)
  }
  if ("origin" %in% remotes$name) "origin" else remotes$name[1]
}

# Force push safety ----------------------------------------------------------

# The server must still have the reviewed tip when Git updates the ref.
# An empty expectation permits creation only. Never retry without the lease.
push_with_lease <- function(
  root,
  remote,
  branch,
  expected,
  delete = FALSE,
  set_upstream = FALSE
) {
  ref <- paste0("refs/heads/", branch)
  source <- if (delete) "" else ref
  lease <- paste0(
    "--force-with-lease=",
    ref,
    ":",
    if (is.na(expected)) "" else expected
  )
  result <- git_cli(
    c(
      "push",
      "--porcelain",
      "--no-follow-tags",
      lease,
      if (set_upstream) "--set-upstream",
      "--",
      remote,
      paste0(source, ":", ref)
    ),
    root,
    ok_fail = TRUE
  )
  if (result$status != 0L) {
    cli::cli_abort(c(
      "Git could not update {.field {remote}/{branch}} with the expected branch tip.",
      "i" = "The branch may have changed or the server may have refused the update.",
      "i" = "Run {.code git.fetch()} and review the branch before trying again."
    ))
  }
  invisible(TRUE)
}

# The commit the server's branch points at, or NA when the branch is not there.
server_branch_sha <- function(root, remote, branch) {
  refs <- tryCatch(
    gert_remote_ls(remote = remote, verbose = FALSE, repo = root),
    error = function(e) {
      cli::cli_abort(
        c(
          "Could not look at {.field {remote}} before the force push, so easygit did not push.",
          "x" = conditionMessage(e)
        )
      )
    }
  )
  hit <- refs$oid[refs$ref == paste0("refs/heads/", branch)]
  if (length(hit) == 1) hit else NA_character_
}

# What a force push would remove: the server's tip and the commits it has that
# the local branch does not.
force_push_lease <- function(root, remote, branch) {
  fetch_quietly(root, remote)
  sha <- server_branch_sha(root, remote, branch)
  lost <- tibble::tibble(commit = character(), message = character())
  if (!is.na(sha)) {
    ab <- tryCatch(
      gert::git_ahead_behind(upstream = sha, ref = "HEAD", repo = root),
      error = function(e) NULL
    )
    n_lost <- if (is.null(ab)) NA_integer_ else as.integer(ab$behind)
    if (is.na(n_lost)) {
      cli::cli_abort(c(
        "easygit could not tell which commits a force push to {.field {remote}/{branch}} would remove, so it did not push.",
        "i" = "Run {.code git.fetch()} and try again."
      ))
    }
    if (n_lost > 0) {
      lost <- gert::git_log(ref = sha, max = n_lost, repo = root)
    }
  }
  list(sha = sha, lost = lost)
}

force_push_details <- function(lease) {
  n <- nrow(lease$lost)
  if (n == 0) {
    return("No commits on the server would be removed.")
  }
  c(
    cli::format_inline(
      "{n} commit{?s} on the server would be removed for everyone:"
    ),
    paste0(
      short_id(lease$lost$commit),
      " ",
      first_line(lease$lost$message),
      if ("author" %in% names(lease$lost)) {
        paste0(" (", sub(" <.*$", "", lease$lost$author), ")")
      }
    )
  )
}

check_force_push_lease <- function(root, remote, branch, lease) {
  now <- server_branch_sha(root, remote, branch)
  if (!identical(now, lease$sha)) {
    cli::cli_abort(c(
      "Someone pushed to {.field {remote}/{branch}} while you were deciding, so easygit did not force push.",
      "i" = "Nothing was changed. Run {.code git.fetch()} and {.code git.history()} to see the new commits, then decide again."
    ))
  }
  invisible(TRUE)
}

fetch_quietly <- function(root, remote) {
  tryCatch(
    gert_fetch(remote = remote, verbose = FALSE, repo = root),
    error = function(e) {
      cli::cli_warn(c(
        "Could not check the remote for updates first: {conditionMessage(e)}",
        "i" = "Trying the push anyway."
      ))
    }
  )
  invisible()
}

report_conflicts <- function(conflicts, kind = "merge") {
  files <- conflict_paths(conflicts)
  cli::cli_alert_danger(
    "Git found conflicts in {length(files)} file{?s}. Nothing was resolved for you."
  )
  cli::cat_bullet(files, bullet = "cross")
  marker <- strrep("<", 7)
  what <- kind
  cli::cli_bullets(c(
    "i" = "Pick which version to keep, one clash at a time: {.code git.resolve()}. ({.code git.conflict_view()} shows them side by side first.)",
    "i" = "Or open each file, look for {.code {marker}} markers, keep what you want and delete the marker lines, then {.code git.stage()} or {.code git.add()} it.",
    "i" = if (kind == "squash merge") {
      "Finish the {what} with {.code git.commit(\"...\")}, or go back to how things were with {.code git.abort()}."
    } else {
      "Finish the {what} with {.code git.continue()}, or go back to how things were with {.code git.abort()}."
    }
  ))
  invisible(files)
}

#' Connect a repository to GitHub, GitLab or another host
#'
#' A *remote* is a copy of your repository on a server. `git.remote()` lists
#' them and `git.remote_add()` connects a new one.
#'
#' @param url Web address of the remote repository, for example
#'   `"https://github.com/user/repo.git"`.
#' @param name Nickname for the remote. `"origin"` is the convention.
#' @param repo Path to the repository.
#'
#' @return `git.remote()` returns a tibble of remote `name`s and `url`s.
#'   `git.remote_add()` invisibly returns the remote name.
#' @family collaboration
#' @export
#' @examples
#' repo <- git.sandbox()
#' git.remote(repo = repo)
#' git.remote_add("https://github.com/example/example.git", repo = repo)
#' git.remote(repo = repo)
git.remote <- function(repo = ".") {
  root <- repo_root(repo)
  out <- tibble::as_tibble(gert::git_remote_list(repo = root))
  out[, intersect(c("name", "url"), names(out)), drop = FALSE]
}

#' @rdname git.remote
#' @export
git.remote_add <- function(url, name = "origin", repo = ".") {
  root <- repo_root(repo)
  if (missing(url)) {
    url <- NULL
  }
  if (!is.character(url) || length(url) != 1 || !nzchar(url)) {
    cli::cli_abort(
      "{.arg url} must be the web address of the remote repository."
    )
  }
  existing <- gert::git_remote_list(repo = root)
  if (name %in% existing$name) {
    cli::cli_abort(c(
      "A remote called {.val {name}} already exists ({existing$url[existing$name == name]}).",
      "i" = "Pick another {.arg name}, or change it with {.code gert::git_remote_set_url()}."
    ))
  }
  gert::git_remote_add(url = url, name = name, repo = root)
  cli::cli_alert_success("Added remote {.field {name}}: {.url {url}}")
  invisible(name)
}

# Bring back edits that git.pull(stash = TRUE) shelved, unless the pull itself
# stopped half way (then they stay safely on the shelf).
restore_stash <- function(root) {
  if (!is.na(operation_in_progress(root))) {
    cli::cli_alert_info(
      "Your shelved edits are safe. Once the {operation_in_progress(root)} is finished, bring them back with {.code git.stash_pop()}."
    )
    return(invisible(FALSE))
  }
  # The git program keeps the shelf entry when popping it conflicts; libgit2
  # may not.
  res <- git_cli(c("stash", "pop"), root, ok_fail = TRUE)
  if (res$status != 0 || nrow(conflict_table(root)) > 0) {
    cli::cli_alert_warning(
      "Your shelved edits clash with the new commits. They are still on the shelf ({.code git.stash_list()}); sort out the conflicts shown by {.code git.status()}."
    )
    return(invisible(FALSE))
  }
  cli::cli_alert_success("Put your uncommitted edits back.")
  invisible(TRUE)
}
