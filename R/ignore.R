#' Keep files out of Git with .gitignore
#'
#' A `.gitignore` file lists files Git should never track: temporary files,
#' large data, and anything private. `git.ignore()` adds patterns to it without
#' you editing the file by hand, skipping any that are already there.
#'
#' * With `global = FALSE` (the default) the patterns go in the project's own
#'   `.gitignore`, which is shared with everyone who clones the project.
#' * With `global = TRUE` they go in a personal ignore file that applies to
#'   *every* repository on your computer and is never shared. This is the
#'   right place for clutter your tools make, such as `.DS_Store` and
#'   `.Rhistory`.
#' * `preset = "r"` adds the usual R and RStudio clutter (`.Rhistory`,
#'   `.RData`, `.Rproj.user/`, `.Renviron`, `.httr-oauth`, `.DS_Store`).
#'
#' A pattern only affects files Git is not already tracking. A file that was
#' committed earlier stays tracked; remove it from Git (keeping your copy) with
#' `git rm --cached <file>` in a terminal, or restore the old state with
#' [git.undo()].
#'
#' @param patterns Character vector of patterns, for example `"data/raw/"`,
#'   `"*.log"` or `"secrets.csv"`.
#' @param preset `"none"` (the default) or `"r"`: add the usual R patterns too.
#' @param global Use your personal, all-projects ignore file instead of the
#'   project's.
#' @param repo Path to the repository (ignored when `global = TRUE`).
#'
#' @return The patterns that were added, invisibly.
#' @family setup
#' @export
#' @examples
#' repo <- git.sandbox()
#' git.ignore(c("data/raw/", "*.log"), preset = "r", repo = repo)
#' readLines(file.path(repo, ".gitignore"))
git.ignore <- function(
  patterns = NULL,
  preset = c("none", "r"),
  global = FALSE,
  repo = "."
) {
  preset <- rlang::arg_match(preset)
  wanted <- c(
    if (preset == "r") r_ignore_patterns(global),
    as.character(patterns)
  )
  wanted <- unique(trimws(wanted[!is.na(wanted)]))
  wanted <- wanted[nzchar(wanted)]
  if (length(wanted) == 0) {
    cli::cli_abort(c(
      "Say what to ignore.",
      "i" = "For example {.code git.ignore(\"data/raw/\")} or {.code git.ignore(preset = \"r\")}."
    ))
  }
  path <- if (global) {
    global_ignore_file()
  } else {
    file.path(repo_root(repo), ".gitignore")
  }
  existing <- if (file.exists(path)) {
    readLines(path, warn = FALSE)
  } else {
    character()
  }
  added <- setdiff(wanted, trimws(existing))
  if (length(added) == 0) {
    cli::cli_alert_success("Already ignored. Nothing to add.")
    return(invisible(character()))
  }
  if (length(existing) && nzchar(existing[length(existing)])) {
    existing <- c(existing, "")
  }
  writeLines(c(existing, added), path)
  where <- if (global) "your personal ignore file" else ".gitignore"
  cli::cli_alert_success(
    "Added {length(added)} pattern{?s} to {where}: {.val {added}}"
  )
  invisible(added)
}

r_ignore_patterns <- function(global = FALSE) {
  c(
    ".Rhistory",
    ".Rapp.history",
    ".RData",
    ".Rdata",
    ".Ruserdata",
    ".Rproj.user/",
    if (!global) ".httr-oauth",
    ".Renviron",
    ".DS_Store"
  )
}

# The personal ignore file, creating the setting if Git has none yet.
global_ignore_file <- function() {
  current <- tryCatch(
    gert::git_config_global_get("core.excludesfile"),
    error = function(e) NULL
  )
  current <- if (is.null(current)) NA_character_ else current
  if (!is.na(current) && nzchar(current)) {
    return(path.expand(current))
  }
  path <- path.expand("~/.gitignore_global")
  gert::git_config_global_set("core.excludesfile", path)
  cli::cli_alert_info("Set Git's personal ignore file to {.file {path}}.")
  path
}
