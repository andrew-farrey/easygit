#' Save your work: stage, commit, and (optionally) push
#'
#' A *commit* is a saved snapshot of your project that lives on **your
#' computer**. Nothing is shared with anyone until you push (see [git.push()]).
#'
#' * `git.commit()` saves a snapshot. With no `files`, it commits everything
#'   that changed (new, edited and deleted files), unless you already staged
#'   specific files with `git.stage()` or `git.add()`, in which case only those
#'   are committed. With `files`, those files are committed along with anything
#'   you had already staged; see `files_only` to commit the named files alone.
#' * `git.commit_push()` commits and then pushes in one step.
#' * `git.stage()` or `git.add()`, and `git.unstage()`, choose exactly which
#'   files go into the next commit, like checking and clearing the Staged boxes
#'   in the RStudio Git pane. Most people never need them. The two staging
#'   names are the same command; `git.add()` is the name Git itself uses.
#'
#' **Secrets are protected, twice.** First, files such as `.Renviron`, `.env`,
#' `.Rhistory`, `.RData`, private keys and anything with "token", "secret" or
#' "password" in the name are never added automatically. They are skipped with a
#' warning. Second, before every commit easygit reads the lines you are about to
#' save and looks for passwords, access tokens and keys inside them (a GitHub or
#' GitLab token, an AWS key, a private key, `password <- "..."`, a password
#' inside a web address, and similar). This catches a secret pasted into an
#' ordinary file such as `analysis.R`, and files you staged yourself. It reads
#' only lines you are adding, so a secret already in your history is not
#' reported again, and very long lines are checked only up to their first 2000
#' characters.
#'
#' Why so careful? Git remembers everything it has ever saved. A secret that is
#' committed stays in the history even after you delete it from the file, and
#' once it is pushed, anyone who can see the project can read it. If the scan
#' finds something, easygit shows the file and line (never the secret itself),
#' commits nothing, and asks what to do: at the console you can answer yes to
#' commit anyway; in a script it stops. To fix it, replace the value with
#' `Sys.getenv("NAME")` and keep the real value in your `.Renviron` file. If it
#' is a false alarm, or you really mean it, add `allow_risky = TRUE` (think
#' twice!), which turns off both checks for that commit.
#'
#' @param message A short description of what you changed, in quotes, for
#'   example `"Updated analysis"`.
#' @param files Optional character vector of files or folders (relative to the
#'   repository root) to include. `NULL` means "everything that changed".
#' @param all If `TRUE`, stage everything that changed even if some files are
#'   already staged.
#' @param files_only Only matters when you name `files`. By default, anything
#'   you had already staged comes along with the files you name, and easygit
#'   tells you which files those were. Set `files_only = TRUE` to make `files`
#'   binding: if anything staged is outside `files`, easygit refuses before
#'   changing anything and names the extra files. Set it for every session with
#'   `options(easygit.files_only = TRUE)`, for example in your `.Rprofile`.
#' @param allow_risky If `TRUE`, skip both secret checks for this commit: allow
#'   files whose names look like secrets, and do not scan their contents.
#'   Use it only when you are sure.
#' @param remote Remote to push to ([git.commit_push()] only). `NULL` uses the
#'   branch's own remote.
#' @param if_behind What [git.commit_push()] does when the remote has commits you
#'   do not have: `"ask"` (the default) shows both sides and asks how to combine
#'   them, then pushes; `"merge"` or `"rebase"` do so without asking; `"stop"`
#'   refuses. See [git.push()].
#' @param repo Path to the repository.
#'
#' @return `git.commit()` and `git.commit_push()` invisibly return an
#'   `easygit_commit` object (id, message and files), or `NULL` when there was
#'   nothing to commit. `git.stage()` or `git.add()`, and `git.unstage()`,
#'   invisibly return the
#'   files they changed.
#' @family saving work
#' @export
#' @examples
#' repo <- git.sandbox()
#' writeLines("x <- 1", file.path(repo, "analysis.R"))
#' git.commit("Add analysis script", repo = repo)
#' git.history(repo = repo)
git.commit <- function(
  message,
  files = NULL,
  all = FALSE,
  allow_risky = FALSE,
  files_only = getOption("easygit.files_only", FALSE),
  repo = "."
) {
  commit_changes(
    message,
    files,
    all,
    allow_risky,
    files_only,
    repo,
    chained = FALSE
  )
}

# The work of git.commit(). `chained` is TRUE when a push follows straight away
# (git.commit_push()), so the "saved locally only, run git.push()" hint, which
# would be wrong a moment before the push, is left out.
commit_changes <- function(
  message,
  files,
  all,
  allow_risky,
  files_only,
  repo,
  chained,
  call = rlang::caller_env()
) {
  if (
    missing(message) ||
      !is.character(message) ||
      length(message) != 1 ||
      is.na(message) ||
      !nzchar(trimws(message))
  ) {
    cli::cli_abort(
      c(
        "A commit needs a message that says what you changed.",
        "i" = "Try {.code git.commit(\"Updated analysis\")}."
      ),
      call = call
    )
  }
  rlang::check_bool(files_only, call = call)
  root <- repo_root(repo)
  check_identity(root, call = call)
  check_no_conflicts(root, call = call)

  staged_now <- staged_status(root)
  keep_staged_only <- is.null(files) && !all && nrow(staged_now) > 0
  skipped <- NULL
  edited_since <- NULL
  newly <- character()
  # What was already staged when the user named `files`: the part that is
  # inside the selection, and the part that would ride along.
  named <- !is.null(files) && !identical(files, ".")
  held <- if (named) {
    in_selection(staged_now$file, rel_to_root(files, root))
  } else {
    rep(FALSE, nrow(staged_now))
  }
  extra <- if (named) staged_now$file[!held] else character()
  if (files_only && length(extra)) {
    cli::cli_abort(
      c(
        "{length(extra)} staged file{?s} {?is/are} outside {.arg files}, and {.code files_only = TRUE} means only the files you name may be committed: {.file {extra}}",
        "i" = "Name {cli::qty(length(extra))}{?it/them} in {.arg files}, run {.code git.unstage()} to take {?it/them} out of the next commit, or use {.code files_only = FALSE} to commit {?it/them} too.",
        "i" = "Nothing was committed or changed."
      ),
      call = call
    )
  }
  if (keep_staged_only) {
    all_pending <- full_status(root)
    skipped <- setdiff(all_pending$file[!all_pending$staged], staged_now$file)
    edited_since <- intersect(
      all_pending$file[!all_pending$staged],
      staged_now$file
    )
  } else {
    newly <- stage_files(
      root,
      files,
      allow_risky = allow_risky,
      staged = staged_now$file[held]
    )
    if (named && length(newly) == 0 && !any(held) && length(extra)) {
      cli::cli_alert_info(
        "Nothing to commit for the files you named. {length(extra)} other file{?s} {?is/are} staged ({.file {extra}}). To commit {?it/them}, run {.code git.commit(\"...\")} without {.arg files}."
      )
      return(invisible(NULL))
    }
  }

  staged <- staged_status(root)
  if (nrow(staged) == 0) {
    cli::cli_alert_info(
      "Nothing to commit. Your working folder matches the last commit."
    )
    return(invisible(NULL))
  }

  # Apply the same conflict marker check as git.continue() when
  # finishing a merge or similar operation by hand.
  if (!is.na(operation_in_progress(root)) || squash_pending(root)) {
    check_no_markers(root, call = call)
  }
  check_secrets(
    root,
    allow_risky,
    unstage = setdiff(newly, staged_now$file),
    call = call
  )
  id <- tryCatch(
    gert::git_commit(message, repo = root),
    error = function(e) explain_error(e, "commit", call = call)
  )
  unlink(file.path(git_dir(root), "SQUASH_MSG"))
  n <- nrow(staged)
  cli::cli_alert_success(
    "Committed {.field {short_id(id)}} on your computer: {first_line(message)} ({n} file{?s})"
  )
  if (length(extra)) {
    cli::cli_alert_warning(
      "Also committed {length(extra)} file{?s} you had staged earlier but did not name: {.file {extra}}. To commit only the files you name, use {.code files_only = TRUE} or {.code options(easygit.files_only = TRUE)}."
    )
  }
  if (length(skipped)) {
    cli::cli_alert_info(
      "{length(skipped)} other changed file{?s} {?was/were} left out because you staged files by hand. Use {.code git.commit(\"...\", all = TRUE)} to include everything."
    )
  }
  if (length(edited_since)) {
    cli::cli_alert_warning(
      "{length(edited_since)} file{?s} changed again after you staged {?it/them}, so the commit holds the staged version: {.file {edited_since}}. Run {.code git.add()} and commit again to include the later edits."
    )
  }
  info <- repo_info(root)
  remotes <- gert::git_remote_list(repo = root)
  if (!chained && nrow(remotes) == 0) {
    cli::cli_alert_info(
      "This repository has no remote yet, so it only exists on this computer."
    )
  } else if (!chained) {
    cli::cli_alert_info(
      "Saved locally only. Nothing has been sent to the remote yet. Run {.code git.push()} to share it."
    )
  }
  invisible(structure(
    list(
      id = id,
      message = message,
      files = staged$file,
      repo = root,
      branch = info$branch
    ),
    class = "easygit_commit"
  ))
}

#' @export
print.easygit_commit <- function(x, ...) {
  cli::cat_line(cli::format_inline(
    "{.strong Commit} {.field {short_id(x$id)}} on {.field {x$branch}}: {first_line(x$message)}"
  ))
  cli::cat_bullet(x$files)
  invisible(x)
}

#' @rdname git.commit
#' @export
git.commit_push <- function(
  message,
  files = NULL,
  all = FALSE,
  allow_risky = FALSE,
  remote = NULL,
  if_behind = c("ask", "merge", "rebase", "stop"),
  files_only = getOption("easygit.files_only", FALSE),
  repo = "."
) {
  if_behind <- rlang::arg_match(if_behind)
  res <- commit_changes(
    message,
    files = files,
    all = all,
    allow_risky = allow_risky,
    files_only = files_only,
    repo = repo,
    chained = TRUE
  )
  tryCatch(
    git.push(remote = remote, if_behind = if_behind, repo = repo),
    error = function(e) {
      cli::cli_alert_warning(
        "Your commit is safe on your computer, but the push did not happen. Fix the problem below, then run {.code git.push()}."
      )
      stop(e)
    }
  )
  invisible(res)
}

#' @rdname git.commit
#' @export
git.stage <- function(files = NULL, allow_risky = FALSE, repo = ".") {
  root <- repo_root(repo)
  staged <- stage_files(root, files, allow_risky = allow_risky)
  if (length(staged)) {
    cli::cli_alert_success(
      "Staged {length(staged)} file{?s} for the next commit."
    )
  }
  invisible(staged)
}

#' @rdname git.commit
#' @export
git.add <- git.stage

#' @rdname git.commit
#' @export
git.unstage <- function(files = NULL, repo = ".") {
  root <- repo_root(repo)
  check_no_conflicts(root)
  st <- staged_status(root)
  targets <- if (is.null(files)) {
    st$file
  } else {
    matching_files(st$file, rel_to_root(files, root))
  }
  if (length(targets) == 0) {
    cli::cli_alert_info("Nothing staged to unstage.")
    return(invisible(character()))
  }
  if (is.na(repo_info(root)$commit)) {
    git_cli(c("rm", "--cached", "-q", "--", targets), root)
  } else {
    git_cli(c("reset", "-q", "--", targets), root)
  }
  cli::cli_alert_success(
    "Unstaged {length(targets)} file{?s}. Your edits are untouched."
  )
  invisible(targets)
}

# Stage files, protecting secrets. Returns the files that were staged.
# `staged` lists files that are already staged: naming one of them is not a
# mistake, so it does not trigger the "nothing to stage" warning.
stage_files <- function(
  root,
  files = NULL,
  allow_risky = FALSE,
  staged = character(),
  call = rlang::caller_env()
) {
  st <- full_status(root)
  pending <- st[!st$staged, , drop = FALSE]
  # Git reports a brand-new folder as one entry ("config/"). Look inside it so
  # secrets hidden in new folders get the same scrutiny as everything else.
  pending <- expand_untracked_dirs(root, pending)
  explicit <- !is.null(files) && !identical(files, ".")
  rel <- character()

  if (explicit) {
    rel <- rel_to_root(files, root)
    targets <- unique(pending$file[in_selection(pending$file, rel)])
    known <- c(pending$file, staged)
    unmatched <- rel[
      !vapply(rel, \(f) any(in_selection(known, f)), logical(1))
    ]
    if (length(unmatched)) {
      cli::cli_warn(
        "Nothing to stage for: {.file {unmatched}} (unchanged, ignored, or not found)."
      )
    }
  } else {
    targets <- unique(pending$file)
  }

  risky <- if (allow_risky) character() else risky_files(targets)
  if (length(risky)) {
    # A secret the user named on purpose is refused loudly; one that merely
    # came along with "everything" or a folder is skipped with a warning.
    named <- intersect(risky, rel)
    if (length(named)) {
      cli::cli_abort(
        c(
          "easygit will not stage files that look like secrets: {.file {named}}",
          "i" = "Add them to {.file .gitignore} instead, or use {.code allow_risky = TRUE} if you are sure."
        ),
        call = call
      )
    }
    cli::cli_warn(c(
      "Skipped {length(risky)} file{?s} that look{?s/} like secrets: {.file {risky}}",
      "i" = "To commit one anyway, name it in {.arg files} and set {.code allow_risky = TRUE}."
    ))
    targets <- setdiff(targets, risky)
  }

  if (length(targets) == 0) {
    return(invisible(character()))
  }
  deleted <- targets[targets %in% pending$file[pending$status == "deleted"]]
  present <- setdiff(targets, deleted)
  if (length(present)) {
    gert::git_add(present, repo = root)
  }
  if (length(deleted)) {
    gert::git_rm(deleted, repo = root)
  }
  invisible(targets)
}

# Which of `paths` fall inside the files or folders named in `selection`.
in_selection <- function(paths, selection) {
  selection <- sub("/+$", "", selection)
  vapply(
    paths,
    \(p) any(p == selection | startsWith(p, paste0(selection, "/"))),
    logical(1),
    USE.NAMES = FALSE
  )
}

# The `paths` named by `selection`; "." means all of them.
matching_files <- function(paths, selection) {
  if ("." %in% selection) {
    return(unique(paths))
  }
  unique(paths[in_selection(paths, selection)])
}

# Replace untracked-folder entries ("dir/") with the files inside them, minus
# anything .gitignore covers.
expand_untracked_dirs <- function(root, pending) {
  is_dir <- endsWith(pending$file, "/")
  if (!any(is_dir)) {
    return(pending)
  }
  inside <- unlist(lapply(pending$file[is_dir], function(d) {
    inner <- list.files(
      file.path(root, d),
      recursive = TRUE,
      all.files = TRUE,
      no.. = TRUE
    )
    paste0(d, inner)
  }))
  inside <- as.character(inside)
  if (length(inside)) {
    inside <- inside[!gert::git_ignore_path_is_ignored(inside, repo = root)]
  }
  expanded <- tibble::tibble(
    file = inside,
    status = rep("new", length(inside)),
    staged = rep(FALSE, length(inside))
  )
  rbind(tibble::as_tibble(pending[!is_dir, , drop = FALSE]), expanded)
}

# Accept paths relative to the repo root or to the working directory.
rel_to_root <- function(paths, root) {
  root <- normalizePath(root, winslash = "/", mustWork = FALSE)
  root <- sub("/+$", "", root)
  vapply(
    paths,
    function(p) {
      if (file.exists(file.path(root, p)) || !file.exists(p)) {
        return(sub("^\\./", "", p))
      }
      full <- normalizePath(p, winslash = "/", mustWork = FALSE)
      if (startsWith(full, paste0(root, "/"))) {
        substring(full, nchar(root) + 2L)
      } else {
        p
      }
    },
    character(1),
    USE.NAMES = FALSE
  )
}

check_identity <- function(root, call = rlang::caller_env()) {
  if (!isTRUE(gert::user_is_configured(repo = root))) {
    cli::cli_abort(
      c(
        "Git does not know who you are yet, so it cannot sign your commits.",
        "i" = "Tell it once with {.code git.identity(\"Your Name\", \"you@example.com\")}."
      ),
      call = call
    )
  }
}

#' Throw away uncommitted changes (carefully)
#'
#' `git.discard()` puts files back the way they were at the last commit. **The
#' edits you discard cannot be recovered**, so easygit shows what will be lost
#' and asks first. Discarding *everything* asks twice.
#'
#' New files that Git is not tracking are never deleted by this function.
#'
#' @param files Files to restore. `NULL` restores every changed file.
#' @param confirm Set to `FALSE` to skip the questions (for scripts).
#' @param repo Path to the repository.
#'
#' @return Invisibly, the files that were restored.
#' @family saving work
#' @export
#' @examples
#' repo <- git.sandbox()
#' writeLines("oops", file.path(repo, "README.md"))
#' git.discard("README.md", confirm = FALSE, repo = repo)
git.discard <- function(files = NULL, confirm = TRUE, repo = ".") {
  root <- repo_root(repo)
  st <- gert::git_status(repo = root)
  tracked <- unique(st$file[st$status != "new"])
  targets <- if (is.null(files)) {
    tracked
  } else {
    matching_files(tracked, rel_to_root(files, root))
  }
  if (length(targets) == 0) {
    cli::cli_alert_info("No tracked changes to discard.")
    return(invisible(character()))
  }
  confirm_action(
    what = "permanently throw away your uncommitted edits to the files below",
    details = targets,
    level = if (is.null(files)) 2L else 1L,
    confirm = confirm
  )
  staged_targets <- intersect(targets, st$file[st$staged])
  if (length(staged_targets) && !is.na(repo_info(root)$commit)) {
    git_cli(c("reset", "-q", "--", staged_targets), root)
  }
  for (f in targets) {
    gert::git_restore(f, ref = "HEAD", repo = root)
  }
  cli::cli_alert_success(
    "Restored {length(targets)} file{?s} to the last commit."
  )
  invisible(targets)
}
