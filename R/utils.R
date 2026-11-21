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
    return(list(branch = na, upstream = na, upstream_ref = na, remote = na, commit = na))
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
ahead_behind <- function(root) {
  ab <- tryCatch(gert::git_ahead_behind(repo = root), error = function(e) NULL)
  if (is.null(ab)) {
    return(c(ahead = NA_integer_, behind = NA_integer_))
  }
  c(ahead = as.integer(ab$ahead), behind = as.integer(ab$behind))
}

# TRUE if there are changes to tracked files (staged or not). Untracked files
# are ignored because they cannot be overwritten by a merge or switch.
has_tracked_changes <- function(root) {
  st <- gert::git_status(repo = root)
  any(!(st$status == "new" & !st$staged))
}

# Run the real `git` executable for the handful of things libgit2 cannot do
# (staged diffs, unstaging, setting the first branch name).
git_available <- function() {
  nzchar(Sys.which("git"))
}

git_cli <- function(args, root, ok_fail = FALSE, call = rlang::caller_env()) {
  if (!git_available()) {
    cli::cli_abort(
      c(
        "This feature needs the {.code git} program, which was not found on your PATH.",
        "i" = "Install it from {.url https://git-scm.com/downloads} and restart R."
      ),
      call = call
    )
  }
  res <- processx::run(
    command = unname(Sys.which("git")),
    args = c("-c", "core.quotepath=false", args),
    wd = root,
    error_on_status = FALSE,
    env = c("current", GIT_TERMINAL_PROMPT = "0", GCM_INTERACTIVE = "never")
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
  if (grepl("authenticat|credential|\\b40[13]\\b|permission denied|access denied|could not read (Username|Password)|too many redirects", msg, ignore.case = TRUE)) {
    hints <- c(
      "i" = "This looks like a sign-in problem. Run {.code git.auth()} to set up or refresh your credentials.",
      "i" = "Check what easygit can see with {.code git.auth_status()}."
    )
  } else if (grepl("resolve host|could not connect|timed out|timeout|network|unreachable|SSL", msg, ignore.case = TRUE)) {
    hints <- c("i" = "This looks like a connection problem. Check your internet or VPN and try again.")
  } else if (grepl("non-fast-forward|rejected|fetch first|not present locally|behind", msg, ignore.case = TRUE)) {
    hints <- c("i" = "The remote has work you don't have yet. Run {.code git.pull()} first, then try again.")
  } else if (grepl("conflict", msg, ignore.case = TRUE)) {
    hints <- c("i" = "Local changes would be overwritten. Commit them with {.code git.commit()} or park them with {.code git.stash()} first.")
  }
  cli::cli_abort(c("Could not {action}.", "x" = "{msg}", hints), call = call, parent = NA)
}

# Files that should never be committed by accident. Matches on the basename.
risky_files <- function(paths) {
  base <- basename(paths)
  patterns <- c(
    "^\\.Renviron", "^\\.Rprofile$", "^\\.Rhistory$", "^\\.RData$", "^\\.httr-oauth$",
    "^\\.env($|\\.)", "^\\.netrc$", "^_netrc$", "^id_(rsa|dsa|ecdsa|ed25519)",
    "\\.(pem|key|p12|pfx|jks|kdbx)$", "(secret|credential|password|token)",
    "^\\.git-credentials$"
  )
  hit <- vapply(base, function(b) any(vapply(patterns, grepl, logical(1), x = b, ignore.case = TRUE)), logical(1))
  unname(paths[hit])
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
    if (ans %in% c("y", "yes")) return(TRUE)
    if (ans %in% c("", "n", "no")) return(FALSE)
    cli::cli_alert_info("Please answer {.val y} or {.val n}.")
  }
}

# Let a person pick one of several options by number. Returns the index.
choose_option <- function(question, options, call = rlang::caller_env()) {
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
      cli::cli_abort("Cancelled. Nothing was changed.", call = call)
    }
    n <- suppressWarnings(as.integer(ans))
    if (!is.na(n) && n >= 1 && n <= length(options)) {
      return(n)
    }
    cli::cli_alert_info("Please type a number from 1 to {length(options)}.")
  }
}

# Ask before doing something that destroys or rewrites work.
#   level 1: a yes/no question.
#   level 2: yes/no, then type a phrase (for history rewrites and mass discards).
# `confirm = FALSE` means the caller explicitly accepted the risk; in a
# non-interactive session nobody can answer, so we refuse unless `confirm = FALSE`.
confirm_action <- function(what, details = NULL, level = 1L, confirm = TRUE,
                           call = rlang::caller_env()) {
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
    cli::cli_abort("Cancelled. Nothing was changed.", call = call)
  }
  if (level >= 2L) {
    phrase <- "I understand"
    ans <- trimws(read_answer(paste0("Type '", phrase, "' to proceed: ")))
    if (!identical(ans, phrase)) {
      cli::cli_abort("Cancelled. Nothing was changed.", call = call)
    }
  }
  invisible(TRUE)
}

# Formatting helpers -----------------------------------------------------------

fmt_ago <- function(time, now = Sys.time()) {
  secs <- as.numeric(difftime(now, time, units = "secs"))
  vapply(secs, function(s) {
    if (is.na(s)) return(NA_character_)
    if (s < 60) return("just now")
    if (s < 3600) return(paste0(floor(s / 60), " min ago"))
    if (s < 86400) return(paste0(floor(s / 3600), " hr ago"))
    if (s < 86400 * 14) return(paste0(floor(s / 86400), " days ago"))
    format(as.Date(now - s), "%Y-%m-%d")
  }, character(1))
}

short_id <- function(id) substr(id, 1, 7)

first_line <- function(x) sub("\n.*$", "", trimws(x))
