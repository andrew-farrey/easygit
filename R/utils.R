# Internal helpers shared by every easygit command ------------------------------

# Is this an interactive session? Wrapped so tests (and scripts) can override it
# with options(easygit.interactive = TRUE/FALSE).
is_interactive <- function() {
  isTRUE(getOption("easygit.interactive", interactive()))
}

# Thin wrapper so tests can mock keyboard input.
read_answer <- function(prompt) {
  readline(prompt)
}

# Locate the repository root for `repo`, or fail with a friendly message.
repo_root <- function(repo = ".", call = rlang::caller_env()) {
  root <- tryCatch(gert::git_find(repo), error = function(e) NULL)
  if (is.null(root)) {
    cli::cli_abort(
      c(
        "{.path {repo}} is not inside a Git repository.",
        "i" = "Start a new one with {.code git.init()}.",
        "i" = "Or download an existing one with {.code git.clone(\"<url>\")}."
      ),
      call = call
    )
  }
  root
}

# Current branch, upstream and remote. Never errors: a brand-new repository with
# no commits simply yields NA fields.
repo_info <- function(root) {
  info <- tryCatch(gert::git_info(root), error = function(e) NULL)
  na <- NA_character_
  if (is.null(info)) {
    return(list(
      branch = na,
      upstream = na,
      upstream_ref = na,
      remote = na,
      commit = na
    ))
  }
  up_ref <- info$upstream
  list(
    branch = info$shorthand,
    upstream = if (is.na(up_ref)) na else sub("^refs/remotes/", "", up_ref),
    upstream_ref = up_ref,
    remote = info$remote,
    commit = info$commit
  )
}

# Commits ahead of / behind the upstream branch; NA when there is no upstream.
ahead_behind <- function(root, upstream = NULL) {
  ab <- tryCatch(
    if (is.null(upstream)) {
      gert::git_ahead_behind(repo = root)
    } else {
      gert::git_ahead_behind(upstream = upstream, repo = root)
    },
    error = function(e) NULL
  )
  if (is.null(ab)) {
    return(c(ahead = NA_integer_, behind = NA_integer_))
  }
  c(ahead = as.integer(ab$ahead), behind = as.integer(ab$behind))
}

# The folder holding Git's own bookkeeping. Usually `<root>/.git`, but in a
# linked worktree `.git` is a file that points elsewhere.
git_dir <- function(root) {
  dot_git <- file.path(root, ".git")
  if (dir.exists(dot_git)) {
    return(dot_git)
  }
  pointer <- tryCatch(
    suppressWarnings(readLines(dot_git, n = 1L, warn = FALSE)),
    error = function(e) character()
  )
  if (length(pointer) == 1 && startsWith(pointer, "gitdir: ")) {
    path <- sub("^gitdir: ", "", pointer)
    return(if (grepl("^([A-Za-z]:|/)", path)) path else file.path(root, path))
  }
  dot_git
}

# Which unfinished operation (if any) is waiting for the person: "merge",
# "rebase", "revert", "cherry-pick", or NA.
operation_in_progress <- function(root) {
  gd <- git_dir(root)
  if (
    dir.exists(file.path(gd, "rebase-merge")) ||
      dir.exists(file.path(gd, "rebase-apply"))
  ) {
    return("rebase")
  }
  if (file.exists(file.path(gd, "MERGE_HEAD"))) {
    return("merge")
  }
  if (file.exists(file.path(gd, "REVERT_HEAD"))) {
    return("revert")
  }
  if (file.exists(file.path(gd, "CHERRY_PICK_HEAD"))) {
    return("cherry-pick")
  }
  # A sequence can stop before Git writes a per-commit conflict marker.
  todo <- file.path(gd, "sequencer", "todo")
  if (file.exists(todo)) {
    first <- readLines(todo, n = 1L, warn = FALSE)
    if (any(startsWith(first, "pick "))) {
      return("cherry-pick")
    }
    if (any(startsWith(first, "revert "))) {
      return("revert")
    }
  }
  NA_character_
}

# Files with unresolved conflicts, as a tibble with the columns ancestor, our
# and their (a path, or NA when that side has no such file).
#
# This asks the git program rather than gert::git_conflicts(): when one side
# deleted a file the other side changed, libgit2 hands gert a missing entry and
# the whole R session crashes. Falls back to gert only when git is not found.
conflict_table <- function(root) {
  if (git_available()) {
    res <- tryCatch(
      git_cli(c("ls-files", "--unmerged"), root, ok_fail = TRUE),
      error = function(e) NULL
    )
    if (!is.null(res) && res$status == 0) {
      return(parse_unmerged(res$stdout))
    }
  }
  tibble::as_tibble(gert::git_conflicts(repo = root))
}

# Lines look like "<mode> <id> <stage><TAB><path>"; stage 1 is the common
# ancestor, 2 is ours and 3 is theirs.
parse_unmerged <- function(text) {
  lines <- strsplit(text, "\n", fixed = TRUE)[[1]]
  lines <- lines[nzchar(lines)]
  if (!length(lines)) {
    return(tibble::tibble(
      ancestor = character(),
      our = character(),
      their = character()
    ))
  }
  path <- sub("^[^\t]*\t", "", lines)
  stage <- as.integer(sub("^.* ([0-9])\t.*$", "\\1", lines))
  files <- unique(path)
  side <- function(n) ifelse(files %in% path[stage == n], files, NA_character_)
  tibble::tibble(ancestor = side(1L), our = side(2L), their = side(3L))
}

# One path per conflicted file, whichever side(s) still have it.
conflict_paths <- function(conflicts) {
  unique(first_present(conflicts$our, conflicts$their, conflicts$ancestor))
}

first_present <- function(...) {
  args <- list(...)
  out <- args[[1]]
  for (a in args[-1]) {
    out <- ifelse(is.na(out), a, out)
  }
  out
}

# gert reports a file that is staged AND edited again afterwards as staged only,
# which hides the later edits: re-running git.stage() or git.add() would do nothing and a
# commit would silently leave them out. Ask the git program which staged files
# have newer edits and report those as unstaged too.
full_status <- function(root) {
  st <- gert::git_status(repo = root)
  if (!any(st$staged) || !git_available()) {
    return(st)
  }
  out <- tryCatch(
    git_cli(c("diff", "--name-only"), root, ok_fail = TRUE)$stdout,
    error = function(e) ""
  )
  edited <- trimws(strsplit(out, "\n", fixed = TRUE)[[1]])
  both <- setdiff(
    intersect(edited[nzchar(edited)], st$file[st$staged]),
    st$file[!st$staged]
  )
  if (!length(both)) {
    return(st)
  }
  extra <- st[rep(1L, length(both)), , drop = FALSE]
  extra$file <- both
  extra$status <- "modified"
  extra$staged <- FALSE
  rbind(st, extra)
}

# What is staged. gert::git_status(staged = TRUE) crashes the whole R session
# when a file is in conflict, so read the full status and filter it instead.
staged_status <- function(root) {
  st <- gert::git_status(repo = root)
  st[st$staged, , drop = FALSE]
}

# A squash merge that has not been committed yet. libgit2 records nothing for
# one, so git.merge() writes Git's own SQUASH_MSG file.
squash_pending <- function(root) {
  file.exists(file.path(git_dir(root), "SQUASH_MSG")) &&
    any(gert::git_status(repo = root)$status != "new")
}

# Refuse while any file is still in conflict.
check_no_conflicts <- function(root, call = rlang::caller_env()) {
  conflicts <- conflict_table(root)
  if (nrow(conflicts) == 0) {
    return(invisible())
  }
  files <- conflict_paths(conflicts)
  cli::cli_abort(
    c(
      "{length(files)} file{?s} {?is/are} still in conflict: {.file {files}}. Nothing was changed.",
      "i" = "Settle each conflict with {.code git.resolve()}, then finish with {.code git.continue()}. Or back out with {.code git.abort()}."
    ),
    call = call
  )
}

# TRUE if there are changes to tracked files (staged or not). Untracked files
# are ignored because they cannot be overwritten by a merge or switch.
has_tracked_changes <- function(root) {
  st <- gert::git_status(repo = root)
  !all((st$status == "new" & !st$staged))
}

# Pushing, fetching and cloning go through libgit2, which asks Git's credential
# helper for the token. When the helper has none, Git Credential Manager (and
# RStudio's askpass) open a sign-in window of their own, which is confusing and
# skips easygit's explanation. These wrappers turn those windows off, so a missing
# token becomes an error that explain_error() can describe. SSH keys are
# unaffected.
without_git_prompts <- function(code) {
  withr::with_envvar(
    c(GCM_INTERACTIVE = "never", GIT_TERMINAL_PROMPT = "0"),
    code
  )
}

# They also hide the "Looking up https credentials..." line the credentials
# package prints on every lookup. Errors still come through.
gert_push <- function(...) {
  suppressMessages(without_git_prompts(gert::git_push(...)))
}
gert_fetch <- function(...) {
  suppressMessages(without_git_prompts(gert::git_fetch(...)))
}
gert_clone <- function(...) {
  suppressMessages(without_git_prompts(gert::git_clone(...)))
}
gert_remote_ls <- function(...) {
  suppressMessages(without_git_prompts(gert::git_remote_ls(...)))
}

# Run the real `git` executable for the handful of things libgit2 cannot do
# (staged diffs, unstaging, setting the first branch name).
git_available <- function() {
  nzchar(Sys.which("git"))
}

git_cli <- function(
  args,
  root,
  ok_fail = FALSE,
  call = rlang::caller_env(),
  stdin = NULL
) {
  if (!git_available()) {
    cli::cli_abort(
      c(
        "This feature needs the {.code git} program, which was not found on your PATH.",
        "i" = "Install it from {.url https://git-scm.com/downloads/} and restart R."
      ),
      call = call
    )
  }
  # GIT_EDITOR=true: never open an editor (for example for a rebase or merge
  # message) that nobody could see or close.
  res <- processx::run(
    command = unname(Sys.which("git")),
    args = c("-c", "core.quotepath=false", args),
    stdin = stdin,
    wd = root,
    error_on_status = FALSE,
    env = c(
      "current",
      GIT_TERMINAL_PROMPT = "0",
      GCM_INTERACTIVE = "never",
      GIT_EDITOR = "true"
    )
  )
  if (res$status != 0 && !ok_fail) {
    err <- trimws(res$stderr)
    cli::cli_abort(c("Git reported a problem.", "x" = "{err}"), call = call)
  }
  res
}

# Turn low-level Git/libgit2 failures into explanations with a next step.
explain_error <- function(e, action, call = rlang::caller_env()) {
  msg <- conditionMessage(e)
  hints <- character()
  if (
    grepl(
      "authenticat|credential|\\b40[13]\\b|permission denied|access denied|could not read (Username|Password)|too many redirects",
      msg,
      ignore.case = TRUE
    )
  ) {
    hints <- c(
      "i" = "This looks like a sign-in problem. Run {.code git.auth()} to set up or refresh your credentials.",
      "i" = "Check what easygit can see with {.code git.auth_status()}."
    )
  } else if (
    grepl(
      "resolve host|could not connect|timed out|timeout|network|unreachable|SSL",
      msg,
      ignore.case = TRUE
    )
  ) {
    hints <- c(
      "i" = "This looks like a connection problem. Check your internet or VPN and try again."
    )
  } else if (
    grepl(
      "non-fast-forward|rejected|fetch first|not present locally|behind",
      msg,
      ignore.case = TRUE
    )
  ) {
    hints <- c(
      "i" = "The remote has work you don't have yet. Run {.code git.pull()} first, then try again."
    )
  } else if (grepl("conflict", msg, ignore.case = TRUE)) {
    hints <- c(
      "i" = "Local changes would be overwritten. Commit them with {.code git.commit()} or park them with {.code git.stash()} first."
    )
  }
  cli::cli_abort(
    c("Could not {action}.", "x" = "{msg}", hints),
    call = call,
    parent = NA
  )
}

# Files that should never be committed by accident. Matches on the basename.
risky_files <- function(paths) {
  base <- basename(paths)
  # `.Renviron.example` and friends are the documented way to share which
  # variables a project needs. They hold names, not values.
  placeholder <- grepl(
    "^[.](Renviron|env)([.].*)?[.](example|sample|template)$",
    base
  )
  patterns <- c(
    "^\\.Renviron",
    "^\\.Rprofile$",
    "^\\.Rhistory$",
    "^\\.RData$",
    "^\\.httr-oauth$",
    "^\\.env($|\\.)",
    "^\\.netrc$",
    "^_netrc$",
    "^id_(rsa|dsa|ecdsa|ed25519)",
    "\\.(pem|key|p12|pfx|jks|kdbx)$",
    "(secret|credential|password|token)",
    "^\\.git-credentials$"
  )
  hit <- vapply(
    base,
    function(b) {
      any(vapply(patterns, grepl, logical(1), x = b, ignore.case = TRUE))
    },
    logical(1)
  )
  unname(paths[hit & !placeholder])
}

# "Are you sure?" prompts ------------------------------------------------------

quips <- c(
  "Past you worked hard on this. Present you is about to undo it.",
  "There is no Ctrl+Z for this one.",
  "Git has a long memory, but this will make it forget.",
  "Measure twice, cut once.",
  "This is the part where we pause dramatically."
)

pick_quip <- function() {
  quips[(as.integer(format(Sys.time(), "%S")) %% length(quips)) + 1L]
}

ask_yes_no <- function(question) {
  repeat {
    ans <- tolower(trimws(read_answer(paste0(question, " [y/N] "))))
    if (ans %in% c("y", "yes")) {
      return(TRUE)
    }
    if (ans %in% c("", "n", "no")) {
      return(FALSE)
    }
    cli::cli_alert_info("Please answer {.val y} or {.val n}.")
  }
}

# Let a person pick one of several options by number. Returns the index.
choose_option <- function(
  question,
  options,
  canceled = "Canceled. Nothing was changed.",
  call = rlang::caller_env()
) {
  if (!is_interactive()) {
    cli::cli_abort(
      c(
        "{question}",
        "i" = "Options: {.val {options}}. Name one explicitly, because nobody is here to ask."
      ),
      call = call
    )
  }
  cli::cat_line(cli::style_bold(question))
  cli::cat_line(paste0("  ", seq_along(options), ": ", options))
  repeat {
    ans <- trimws(read_answer("Number (blank to cancel): "))
    if (!nzchar(ans)) {
      cancel(canceled)
    }
    n <- suppressWarnings(as.integer(ans))
    if (!is.na(n) && n >= 1 && n <= length(options)) {
      return(n)
    }
    cli::cli_alert_info("Please type a number from 1 to {length(options)}.")
  }
}

# A person saying "no" is not a failure, so at the console it ends quietly with
# a plain note instead of "Error in ...". The condition is still signaled first
# (it counts as an error), so code that wraps a step in tryCatch(), and
# scripts, behave exactly as they would with an error.
cancel <- function(message = "Canceled. Nothing was changed.") {
  cnd <- structure(
    class = c("easygit_canceled", "error", "condition"),
    list(message = message, call = NULL)
  )
  signal_cancel(cnd)
  if (at_console()) {
    cli::cli_alert_info(message)
    invokeRestart("abort")
  }
  stop(cnd)
}

# Thin wrappers so tests can pretend to be a person at the console. (A test
# runner treats any signaled error as a failure, even one that is handled later.)
signal_cancel <- function(cnd) signalCondition(cnd)

at_console <- function() {
  interactive() && !identical(Sys.getenv("TESTTHAT"), "true")
}

# Ask before doing something that destroys or rewrites work.
#   level 1: a yes/no question.
#   level 2: yes/no, then type a phrase (for history rewrites and mass discards).
# `confirm = FALSE` means the caller explicitly accepted the risk; in a
# non-interactive session nobody can answer, so we refuse unless `confirm = FALSE`.
confirm_action <- function(
  what,
  details = NULL,
  level = 1L,
  confirm = TRUE,
  call = rlang::caller_env()
) {
  if (isFALSE(confirm)) {
    return(invisible(TRUE))
  }
  if (!is_interactive()) {
    cli::cli_abort(
      c(
        "This would {what}, so easygit needs a human to confirm.",
        "i" = "Run it in an interactive session, or add {.code confirm = FALSE} if you are certain."
      ),
      call = call
    )
  }
  cli::cli_alert_warning("This will {what}.")
  if (length(details)) {
    shown <- utils::head(details, 15)
    cli::cat_bullet(shown, bullet = "bullet")
    if (length(details) > 15) {
      cli::cat_line("  ... and ", length(details) - 15, " more")
    }
  }
  if (level >= 2L) {
    cli::cli_alert_danger(pick_quip())
  }
  if (!ask_yes_no("Continue?")) {
    cancel()
  }
  if (level >= 2L) {
    phrase <- "I understand"
    ans <- trimws(read_answer(paste0("Type '", phrase, "' to proceed: ")))
    if (!identical(ans, phrase)) {
      cancel()
    }
  }
  invisible(TRUE)
}

# Formatting helpers -----------------------------------------------------------

fmt_ago <- function(time, now = Sys.time()) {
  secs <- as.numeric(difftime(now, time, units = "secs"))
  vapply(
    secs,
    function(s) {
      if (is.na(s)) {
        return(NA_character_)
      }
      if (s < 60) {
        return("just now")
      }
      if (s < 3600) {
        return(paste0(floor(s / 60), " min ago"))
      }
      if (s < 86400) {
        return(paste0(floor(s / 3600), " hr ago"))
      }
      if (s < 86400 * 14) {
        return(paste0(floor(s / 86400), " days ago"))
      }
      format(as.Date(now - s), "%Y-%m-%d")
    },
    character(1)
  )
}

short_id <- function(id) substr(id, 1, 7)

first_line <- function(x) sub("\n.*$", "", trimws(x))
