# Keeping a token in ~/.Renviron ---------------------------------------------------
#
# The file R reads at startup to set environment variables. It is plain text,
# so this is a convenience choice, not a secure one: see git.auth().
#
# Which file does R read? R_ENVIRON_USER if set; otherwise a ".Renviron" in the
# working directory if there is one; otherwise ~/.Renviron. easygit writes to
# the user-level file, and warns when a project-level one would hide it.

renviron_path <- function() {
  explicit <- getOption("easygit.renviron")
  if (!is.null(explicit)) {
    return(explicit)
  }
  from_env <- Sys.getenv("R_ENVIRON_USER", "")
  if (nzchar(from_env)) from_env else file.path(path.expand("~"), ".Renviron")
}

# "git.mycompany.com" -> "GIT_MYCOMPANY_COM" # nolint: commented_code_linter
host_slug <- function(host) {
  slug <- toupper(gsub("[^A-Za-z0-9]+", "_", host))
  gsub("^_+|_+$", "", slug)
}

# The variable easygit writes a token to. github.com and gitlab.com keep the
# names other tools already use; every other server gets its own, so two GitLab
# servers can never share (or overwrite) one token.
token_env_var_name <- function(host, provider) {
  if (host %in% c("github.com", "www.github.com")) {
    return("GITHUB_PAT")
  }
  if (host == "gitlab.com") {
    return("GITLAB_PAT")
  }
  prefix <- switch(
    provider,
    github = "GITHUB_PAT",
    gitlab = "GITLAB_PAT",
    "GIT_PAT"
  )
  paste0(prefix, "_", host_slug(host))
}

# Every host-specific name easygit will read, whatever the provider.
host_env_vars <- function(host) {
  paste0(c("GITLAB_PAT", "GITHUB_PAT", "GIT_PAT"), "_", host_slug(host))
}

read_renviron_lines <- function() {
  path <- renviron_path()
  if (file.exists(path)) readLines(path, warn = FALSE) else character()
}

line_defines <- function(lines, var) {
  grepl(paste0("^[[:space:]]*", var, "[[:space:]]*="), lines)
}

renviron_has <- function(var) {
  any(line_defines(read_renviron_lines(), var))
}

# A project-level .Renviron that R reads instead of the user-level one.
renviron_shadowed_by <- function() {
  project <- file.path(getwd(), ".Renviron")
  if (
    !nzchar(Sys.getenv("R_ENVIRON_USER", "")) &&
      file.exists(project) &&
      !identical(
        normalizePath(project, winslash = "/"),
        normalizePath(renviron_path(), winslash = "/", mustWork = FALSE)
      )
  ) {
    project
  } else {
    NULL
  }
}

# Add or replace one line, leaving every other line exactly as it was. Returns
# TRUE if an existing line was replaced.
renviron_set <- function(var, value, host = NULL, note = NULL) {
  stopifnot(grepl("^[A-Za-z_][A-Za-z0-9_]*$", var), !grepl("[\r\n]", value))
  path <- renviron_path()
  lines <- read_renviron_lines()
  hit <- which(line_defines(lines, var))
  entry <- paste0(var, "=", value)

  if (length(hit)) {
    lines[hit[1]] <- entry
    if (length(hit) > 1) lines <- lines[-hit[-1]]
  } else {
    note <- paste0(
      "# easygit: ",
      note %||%
        paste0("sign-in token", if (!is.null(host)) paste0(" for ", host)),
      ", added ",
      format(Sys.Date()),
      ". Permanent until you change or delete the line below."
    )
    if (length(lines) && nzchar(lines[length(lines)])) {
      lines <- c(lines, "")
    }
    lines <- c(lines, note, entry)
  }

  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  writeLines(lines, path)
  # Others on a shared server should not be able to read it
  if (.Platform$OS.type == "unix") {
    Sys.chmod(path, "600")
  }
  length(hit) > 0
}

# Remove the line (and the easygit note directly above it). Returns TRUE if
# something was removed.
renviron_unset <- function(var) {
  lines <- read_renviron_lines()
  hit <- which(line_defines(lines, var))
  if (length(hit) == 0) {
    return(FALSE)
  }
  drop <- hit
  above <- hit - 1L
  note <- above[
    above >= 1L & grepl("^# easygit: ", lines[pmax(above, 1L)])
  ]
  drop <- c(drop, note)
  writeLines(lines[-drop], renviron_path())
  TRUE
}

# Save a token to ~/.Renviron, make it available in this session, and say plainly
# what that means.
renviron_save <- function(var, token, host, also_git_store = FALSE) {
  replaced <- renviron_set(var, token, host)
  do.call(Sys.setenv, stats::setNames(list(token), var))
  path <- renviron_path()
  cli::cli_alert_success(
    if (replaced) {
      "Replaced {.field {var}} in {.file {path}}."
    } else {
      "Saved {.field {var}} in {.file {path}}."
    }
  )
  cli::cli_bullets(c(
    "i" = "It {.strong stays there} and loads in every R session you start, until you overwrite it or delete the line. {.code git.auth_remove(\"{host}\")} deletes it for you.",
    "i" = "It works in this session now. No restart needed.",
    "!" = "{.file .Renviron} is a plain text file. Anyone who can read your files can read the token, so keep it out of shared folders and backups.",
    if (!also_git_store) {
      c(
        "i" = "This covers the CI and merge request commands. {.code git.push()} and {.code git.pull()} over HTTPS need the token in Git's credential store too: run {.code git.auth(\"{host}\", keep = \"both\")}, or use SSH."
      )
    }
  ))
  shadow <- renviron_shadowed_by()
  if (!is.null(shadow)) {
    cli::cli_alert_warning(
      "This folder has its own {.file {shadow}}, which R reads {.emph instead} of the file above. Sessions started from here will not see the token."
    )
  }
  invisible(replaced)
}

# A hidden prompt for a secret. In RStudio this is the password box; elsewhere
# the console does not echo what is typed. Wrapped so tests can answer it.
read_secret <- function(prompt) {
  answer <- askpass::askpass(prompt)
  if (is.null(answer)) "" else trimws(answer)
}
