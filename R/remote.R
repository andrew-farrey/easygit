#' Share and receive work: push, pull and fetch
#'
#' * `git.push()` uploads your local commits to the remote (GitHub, GitLab, ...).
#' * `git.pull()` downloads new commits from the remote and brings them in.
#' * `git.fetch()` only *looks*: it downloads information about new remote
#'   commits without changing any of your files.
#'
#' `git.pull()` is deliberately cautious. It only fast-forwards (adds the
#' remote's new commits on top of yours) unless you ask it to merge with
#' `merge = TRUE`. If both you and the remote have new commits it stops and
#' explains instead of guessing. It never resolves conflicts for you.
#'
#' `git.push()` refuses to overwrite remote work. Forced pushes
#' (`force = TRUE`) rewrite shared history, so they require a double
#' confirmation.
#'
#' @param remote Name of the remote (usually `"origin"`). `NULL` uses the
#'   branch's own remote.
#' @param force Push even if it overwrites commits on the remote. Dangerous.
#' @param merge For `git.pull()`: allow a merge commit when your branch and the
#'   remote have both moved on.
#' @param confirm Set to `FALSE` to skip confirmation questions (scripts).
#' @param repo Path to the repository.
#'
#' @return `git.push()` and `git.pull()` invisibly return `TRUE` when something
#'   was transferred and `FALSE` when there was nothing to do (or, for
#'   `git.pull()`, when it stopped to ask you to choose). `git.fetch()`
#'   invisibly returns the number of new commits waiting on the remote.
#' @family collaboration
#' @export
#' @examples
#' # A sandbox with a local "remote" so we can practice safely
#' repo <- git.sandbox(remote = TRUE)
#' writeLines("x <- 1", file.path(repo, "analysis.R"))
#' git.commit("Add analysis", repo = repo)
#' git.push(repo = repo)
#' git.pull(repo = repo)
git.push <- function(remote = NULL, force = FALSE, confirm = TRUE, repo = ".") {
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

  has_upstream <- !is.na(info$upstream)
  if (has_upstream) {
    fetch_quietly(root, target)
    ab <- ahead_behind(root)
    if (!is.na(ab[["behind"]]) && ab[["behind"]] > 0 && !force) {
      cli::cli_abort(c(
        "The remote has {ab[['behind']]} commit{?s} you don't have yet, so pushing would overwrite them.",
        "i" = "Run {.code git.pull()} first, then {.code git.push()} again."
      ))
    }
    if (!is.na(ab[["ahead"]]) && ab[["ahead"]] == 0 && !force) {
      cli::cli_alert_success("Nothing to push. The remote already has all your commits.")
      return(invisible(FALSE))
    }
    n_ahead <- ab[["ahead"]]
    pending <- gert::git_log(max = max(n_ahead, 1L), repo = root)
    cli::cli_alert_info("Pushing {n_ahead} commit{?s} to {.field {target}/{info$branch}}:")
    cli::cat_bullet(paste(short_id(pending$commit), first_line(pending$message))[seq_len(min(n_ahead, 10L))])
  } else {
    cli::cli_alert_info("Publishing branch {.field {info$branch}} to {.field {target}} for the first time.")
  }

  if (isTRUE(force)) {
    confirm_action(
      what = paste0("overwrite the history of ", target, "/", info$branch, " (a force push)"),
      details = "Anyone else working on this branch may lose commits or hit confusing errors.",
      level = 2L, confirm = confirm
    )
  }

  tryCatch(
    gert::git_push(
      remote = target, force = force, verbose = FALSE, repo = root,
      set_upstream = if (has_upstream) NULL else TRUE
    ),
    error = function(e) explain_error(e, "push to the remote")
  )
  cli::cli_alert_success("Pushed to {.field {target}/{info$branch}}. Your commits are now shared.")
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
    gert::git_fetch(remote = target, verbose = FALSE, repo = root),
    error = function(e) explain_error(e, "check the remote for updates")
  )
  behind <- ahead_behind(root)[["behind"]]
  if (is.na(behind) || behind == 0) {
    cli::cli_alert_success("Checked {.field {target}}. Nothing new for this branch.")
    behind <- 0L
  } else {
    cli::cli_alert_info("{behind} new commit{?s} waiting on {.field {target}}. Run {.code git.pull()} to bring {?it/them} in.")
  }
  invisible(behind)
}

#' @rdname git.push
#' @export
git.pull <- function(merge = FALSE, remote = NULL, repo = ".") {
  root <- repo_root(repo)
  info <- repo_info(root)
  if (is.na(info$branch)) {
    cli::cli_abort("There are no commits here yet, so there is nothing to pull into.")
  }
  if (is.na(info$upstream)) {
    cli::cli_abort(c(
      "Branch {.field {info$branch}} is not linked to a remote branch yet.",
      "i" = "Publish it first with {.code git.push()}."
    ))
  }
  target <- remote %||% info$remote
  tryCatch(
    gert::git_fetch(remote = target, verbose = FALSE, repo = root),
    error = function(e) explain_error(e, "check the remote for updates")
  )
  ab <- ahead_behind(root)
  ahead <- ab[["ahead"]]
  behind <- ab[["behind"]]

  if (is.na(behind) || behind == 0) {
    cli::cli_alert_success("Already up to date.")
    if (!is.na(ahead) && ahead > 0) {
      cli::cli_alert_info("You have {ahead} local commit{?s} not pushed yet. Run {.code git.push()}.")
    }
    return(invisible(FALSE))
  }

  if (has_tracked_changes(root)) {
    cli::cli_abort(c(
      "You have uncommitted changes, and {behind} new commit{?s} {?is/are} waiting on the remote.",
      "i" = "Save yours first with {.code git.commit()}, or set them aside with {.code git.stash()}, then pull again."
    ))
  }

  if (ahead > 0 && !merge) {
    cli::cli_alert_warning(
      "Your branch and the remote have both moved on ({ahead} local, {behind} remote commit{?s}). easygit will not merge them silently."
    )
    cli::cli_bullets(c(
      "i" = "To combine them with a merge commit: {.code git.pull(merge = TRUE)}",
      "i" = "To replay your commits on top of the remote's: {.code git.rebase()}",
      "i" = "To see what is coming first: {.code git.history(branch = \"{info$upstream}\")}"
    ))
    return(invisible(FALSE))
  }

  tryCatch(
    gert::git_merge(info$upstream_ref, commit = TRUE, repo = root),
    error = function(e) explain_error(e, "bring in the remote's commits")
  )
  conflicts <- gert::git_conflicts(repo = root)
  if (nrow(conflicts) > 0) {
    report_conflicts(conflicts)
    return(invisible(FALSE))
  }
  cli::cli_alert_success("Pulled {behind} new commit{?s} from {.field {info$upstream}}.")
  invisible(TRUE)
}

# The branch's own remote if it has one, else "origin", else the first listed
# (Git lists remotes alphabetically, so "first" alone could be the wrong server).
default_remote <- function(info, remotes) {
  if (!is.na(info$remote)) {
    return(info$remote)
  }
  if ("origin" %in% remotes$name) "origin" else remotes$name[1]
}

fetch_quietly <- function(root, remote) {
  tryCatch(
    gert::git_fetch(remote = remote, verbose = FALSE, repo = root),
    error = function(e) {
      cli::cli_warn(c(
        "Could not check the remote for updates first: {conditionMessage(e)}",
        "i" = "Trying the push anyway."
      ))
    }
  )
  invisible()
}

report_conflicts <- function(conflicts) {
  files <- unique(conflicts$our)
  cli::cli_alert_danger("Git found conflicts in {length(files)} file{?s}. Nothing was resolved for you.")
  cli::cat_bullet(files, bullet = "cross")
  marker <- strrep("<", 7)
  cli::cli_bullets(c(
    "i" = "Open each file, look for {.code {marker}} markers, and keep the version you want.",
    "i" = "Then run {.code git.add()} and {.code git.commit(\"Resolve conflicts\")}.",
    "i" = "Or go back to how things were with {.code git.merge_abort()}."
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
  if (missing(url)) url <- NULL
  if (!is.character(url) || length(url) != 1 || !nzchar(url)) {
    cli::cli_abort("{.arg url} must be the web address of the remote repository.")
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
