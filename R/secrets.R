# Secret scan -------------------------------------------------------------------
#
# Looks at what is about to be committed (the staged copy, not the file on
# disk) and reports passwords, tokens and keys. Findings are file, line and a
# plain-language kind. The secret itself is never returned, printed or logged.

# Credentials with a distinctive format. A match is reported as is.
secret_formats <- c(
  "GitHub token" = "\\bgh[pousr]_[A-Za-z0-9]{36,}",
  "GitHub token" = "\\bgithub_pat_[A-Za-z0-9_]{22,}",
  "GitLab token" = "\\bglpat-[A-Za-z0-9_-]{20,}",
  "AWS access key" = "\\b(AKIA|ASIA)[0-9A-Z]{16}\\b",
  "Slack token" = "\\bxox[baprs]-[A-Za-z0-9-]{10,}",
  "API key (sk-)" = "\\bsk-[A-Za-z0-9_-]{32,}",
  "Stripe key" = "\\b[sr]k_live_[A-Za-z0-9]{20,}",
  "Google API key" = "\\bAIza[0-9A-Za-z_-]{35}",
  "private key" = "-----BEGIN ([A-Z0-9]+ )*PRIVATE KEY( BLOCK)?-----"
)

# A name that says "this is a secret" followed by a quoted literal value. The
# value is the last capture group in each of these.
secret_name <- paste0(
  "(password|passwd|pwd|secret|token|api[_-]?key|apikey|access[_-]?key|",
  "private[_-]?key|(?<![a-z])pw(?![a-z]))"
)
secret_assignment <- paste0(
  "(?i)",
  secret_name,
  "[A-Za-z0-9_.]*[\"']?\\s*(?:<-|=|:)\\s*[\"']([^\"'\\s]{8,})[\"']"
)
# The same idea for an unquoted `NAME=value` line, as in .Renviron or .env.
secret_setting <- paste0(
  "^\\s*(?:export\\s+)?[A-Za-z0-9_]*",
  "(?:PAT|TOKEN|SECRET|PASSWORD|PASSWD|PW|PWD|API_?KEY|ACCESS_?KEY)",
  "[A-Za-z0-9_]*\\s*=\\s*([^\"'\\s#]{8,})"
)
# A password written into a web address: scheme://user:password@host
secret_url <- "[A-Za-z][A-Za-z0-9+.-]*://[^/\\s:@\"']+:([^/\\s:@\"']{3,})@"

# Values that are obviously stand-ins, not real credentials.
placeholder_value <- function(x) {
  grepl(
    paste0(
      "^([xX*.#-]+|[<{$%].*|(password|passwd|secret|token|apikey|api_key|",
      "pass|pwd|true|false|null|none)|",
      ".*(your|example|placeholder|changeme|change-me|dummy|redacted|replace|",
      "sample).*|.*[.](csv|txt|json|rds|rda|R|yml|yaml|md|xlsx))$"
    ),
    x,
    ignore.case = TRUE
  )
}

# True where `x` holds a real-looking value in the last capture group of `pat`
# (any match on the line counts, so a stand-in earlier on the line cannot hide
# a real value later on it).
has_real_value <- function(x, pat) {
  vapply(
    x,
    \(line) {
      m <- gregexpr(pat, line, perl = TRUE)[[1]]
      start <- attr(m, "capture.start")
      len <- attr(m, "capture.length")
      last <- ncol(start)
      values <- substring(line, start[, last], start[, last] + len[, last] - 1L)
      !all(placeholder_value(values))
    },
    logical(1),
    USE.NAMES = FALSE
  )
}

# What each line looks like, or NA: a vector the same length as `text`.
secret_kinds <- function(text) {
  text <- substr(text, 1L, 2000L)
  kinds <- rep(NA_character_, length(text))
  for (i in seq_along(secret_formats)) {
    hit <- is.na(kinds) & grepl(secret_formats[[i]], text, perl = TRUE)
    kinds[hit] <- names(secret_formats)[i]
  }
  for (pat in c(secret_assignment, secret_setting, secret_url)) {
    maybe <- which(is.na(kinds) & grepl(pat, text, perl = TRUE))
    if (length(maybe)) {
      real <- has_real_value(text[maybe], pat)
      kinds[maybe[real]] <- if (identical(pat, secret_url)) {
        "password in a web address"
      } else {
        "password or token"
      }
    }
  }
  kinds
}

# Scan what is staged. Returns a data frame with `file`, `line` (NA for a
# whole-file finding) and `kind`; zero rows when nothing looks wrong.
scan_staged <- function(root) {
  st <- staged_status(root)
  staged <- st$file
  # Taking a secret file out of the project is always fine, so a deletion is
  # never flagged by its name.
  by_name <- risky_files(st$file[st$status != "deleted"])
  out <- data.frame(
    file = by_name,
    line = rep(NA_integer_, length(by_name)),
    kind = rep("file name looks like a secret store", length(by_name)),
    stringsAsFactors = FALSE
  )
  if (length(staged) == 0) {
    return(out)
  }
  if (!git_available()) {
    cli::cli_warn(c(
      "The contents of your files were not scanned for passwords or tokens, only their names.",
      "i" = "Install Git from {.url https://git-scm.com/downloads/} to turn the scan on."
    ))
    return(out)
  }
  patch <- git_cli(
    c(
      "diff",
      "--cached",
      "--no-color",
      "--no-ext-diff",
      "-U0",
      "--src-prefix=a/",
      "--dst-prefix=b/"
    ),
    root
  )$stdout
  lines <- strsplit(patch, "\r?\n")[[1]]
  n <- length(lines)
  diffs <- which(startsWith(lines, "diff --git "))
  if (n == 0 || length(diffs) == 0) {
    return(out)
  }
  # The "+++ b/file" line is the first one after each "diff --git" header (a
  # binary file has none). Everything else starting with "+" is an added line.
  plus3 <- which(startsWith(lines, "+++ "))
  nxt <- plus3[findInterval(diffs, plus3) + 1L]
  limit <- c(diffs[-1], n + 1L)
  header <- ifelse(!is.na(nxt) & nxt < limit, nxt, NA_integer_)
  files <- ifelse(
    is.na(header),
    NA_character_,
    sub("\t.*$", "", sub("^[+]{3} b/", "", lines[header]))
  )
  hunks <- which(startsWith(lines, "@@"))
  starts <- as.integer(sub("^@@ -[0-9,]+ [+]([0-9]+).*$", "\\1", lines[hunks]))
  added <- startsWith(lines, "+") & !(seq_len(n) %in% header)
  idx <- which(added)
  if (length(idx) == 0) {
    return(out)
  }
  adds <- cumsum(added)
  h <- findInterval(idx, hunks)
  number <- starts[h] + (adds[idx] - adds[hunks[h]]) - 1L
  file <- files[findInterval(idx, diffs)]
  kind <- secret_kinds(substring(lines[idx], 2L))
  keep <- !is.na(kind) & !is.na(file)
  if (!any(keep)) {
    return(out)
  }
  rbind(
    out,
    data.frame(
      file = file[keep],
      line = as.integer(number[keep]),
      kind = kind[keep],
      stringsAsFactors = FALSE
    )
  )
}

# Refuse, or ask, before a commit that would contain something like a secret.
#   `unstage` are files easygit itself staged for this attempt; they are put
#   back on refusal so that fixing the file and trying again commits the fix.
# Returns invisibly when it is fine to go on.
check_secrets <- function(
  root,
  allow_risky,
  unstage = character(),
  what = "committed",
  call = rlang::caller_env()
) {
  if (allow_risky) {
    return(invisible())
  }
  found <- scan_staged(root)
  if (nrow(found) == 0) {
    return(invisible())
  }
  where <- ifelse(
    is.na(found$line),
    found$file,
    paste0(found$file, ", line ", found$line)
  )
  # Doubled braces so cli prints file names literally.
  shown <- gsub(
    "([{}])",
    "\\1\\1",
    utils::head(paste0(where, ": ", found$kind), 15)
  )
  shown <- stats::setNames(shown, rep("x", length(shown)))
  more <- if (nrow(found) > 15) {
    c("x" = paste0("... and ", nrow(found) - 15, " more"))
  }
  risk <- "Git remembers everything it has ever saved. A secret that is committed stays in the history even after you delete it, and once it is pushed anyone who can see the project can read it."
  head_line <- "{nrow(found)} place{?s} in what you are about to commit look{?s/} like a password, token or key."
  put_back <- function() {
    mine <- intersect(
      unstage,
      staged_status(root)$file
    )
    if (length(mine)) {
      if (is.na(repo_info(root)$commit)) {
        git_cli(c("rm", "--cached", "-q", "--", mine), root)
      } else {
        git_cli(c("reset", "-q", "--", mine), root)
      }
    }
  }
  if (!is_interactive()) {
    put_back()
    cli::cli_abort(
      c(
        paste0("Nothing was {what}: ", head_line),
        shown,
        more,
        "i" = risk,
        "i" = "Replace each one with a lookup such as {.code Sys.getenv(\"NAME\")}, and keep the real value in your {.file .Renviron} file, which easygit never commits.",
        "i" = "If these are not real secrets, run the command again with {.code allow_risky = TRUE}.",
        "i" = "Files you staged yourself stay staged. After editing one, run {.code git.add()} to stage the fix, or {.code git.unstage()} to take it out."
      ),
      call = call
    )
  }
  cli::cli_alert_warning(head_line)
  cli::cli_bullets(c(shown, more))
  cli::cli_alert_info(risk)
  if (!ask_yes_no("Commit anyway?")) {
    put_back()
    cancel(paste0("Canceled. Nothing was ", what, "."))
  }
  invisible()
}
