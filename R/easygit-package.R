#' easygit: Git, GitHub and GitLab from simple R console commands
#'
#' easygit makes version control feel like a native R feature. A small
#' vocabulary of `git.` commands covers the routine workflow, prints readable
#' output, returns tibbles you can analyze, and adds safety rails so you never
#' silently lose work.
#'
#' Start with [git.help()] for the whole vocabulary, or read
#' `vignette("easygit")`. If a word on the console or in a help page is new to
#' you, [git.glossary()] explains it without leaving R.
#'
#' @section The five commands most people need:
#' * [git.status()]: what changed?
#' * [git.commit()]: save a snapshot on your computer.
#' * [git.push()]: share it.
#' * [git.pull()]: get your collaborators' work.
#' * [git.auth()]: sign in to GitHub or GitLab.
#'
#' @keywords internal
"_PACKAGE"

#' @importFrom rlang %||%
NULL
