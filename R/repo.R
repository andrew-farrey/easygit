#' Start or download a repository
#'
#' * `git.init()` turns a folder into a Git repository.
#' * `git.clone()` downloads a repository from GitHub, GitLab or another host.
#'
#' @param path For `git.init()`: the folder to start tracking (created if
#'   needed). For `git.clone()`: where to put the download; `NULL` uses the
#'   repository's name in the current folder.
#' @param branch For `git.init()`: name of the first branch. `NULL`, the
#'   default, uses the name you saved with [git.default_branch()], or `"main"`
#'   if you have not saved one. For `git.clone()`: which branch to check out
#'   (`NULL` for the remote's default).
#' @param url Web address or SSH address of the repository to download, or just
#'   `"owner/name"` (GitHub) or `"group/name"` (GitLab), completed using `host`.
#' @param host Server for an `"owner/name"` shorthand, for example
#'   `"github.com"` or `"git.mycompany.com"`. If you are signed in to only one
#'   server, that one is used.
#'
#' @return The path to the repository, invisibly.
#' @family setup
#' @export
#' @examples
#' dir <- file.path(tempdir(), "my-project")
#' git.init(dir)
#' git.status(repo = dir)
git.init <- function(path = ".", branch = NULL) {
  if (is.null(branch)) {
    saved <- global_default_branch()
    branch <- if (!is.na(saved) && plain_branch_name(saved)) saved else "main"
  } else if (!plain_branch_name(branch)) {
    cli::cli_abort(
      "{.arg branch} must be a plain branch name such as {.val main}, not {.val {branch}}."
    )
  }
  if (!dir.exists(path)) {
    dir.create(path, recursive = TRUE)
  }
  found <- tryCatch(gert::git_find(path), error = function(e) NULL)
  if (
    !is.null(found) &&
      identical(
        normalizePath(found, winslash = "/"),
        normalizePath(path, winslash = "/")
      )
  ) {
    cli::cli_alert_info("{.path {path}} is already a Git repository.")
    return(invisible(path))
  }
  if (!is.null(found)) {
    cli::cli_alert_warning(
      "{.path {path}} is inside another Git repository ({.path {found}}). Nesting repositories causes confusing behavior: the outer one will not track this folder's files."
    )
  }
  warn_synced_folder(path)
  gert::git_init(path)
  root <- normalizePath(path, winslash = "/")
  # Point HEAD at the branch the first commit will create. Writing the file
  # directly needs no git program.
  writeLines(
    paste0("ref: refs/heads/", branch),
    file.path(root, ".git", "HEAD")
  )
  cli::cli_alert_success("Started a new Git repository in {.path {root}}")
  cli::cli_bullets(c(
    "i" = "Next: add some files, then run {.code git.commit(\"First commit\")}.",
    "i" = "To put it on GitHub or GitLab, run {.code git.project_new(push = TRUE)}, or connect an existing project with {.code git.remote_add(\"<url>\")}."
  ))
  invisible(path)
}

# Letters, digits and . _ / - only: names that are safe in HEAD and on every
# server.
plain_branch_name <- function(x) {
  is.character(x) && length(x) == 1 && grepl("^[A-Za-z0-9._/-]+$", x)
}

#' @rdname git.init
#' @export
git.clone <- function(url, path = NULL, branch = NULL, host = NULL) {
  if (missing(url)) {
    url <- NULL
  }
  if (!is.character(url) || length(url) != 1 || !nzchar(url)) {
    cli::cli_abort(
      "{.arg url} must be the address of the repository, e.g. {.val https://github.com/user/repo.git}."
    )
  }
  url <- expand_shorthand(url, host)
  if (is.null(path)) {
    path <- sub("\\.git$", "", basename(sub("/+$", "", url)))
  }
  warn_synced_folder(dirname(path))
  if (
    dir.exists(path) &&
      length(list.files(path, all.files = TRUE, no.. = TRUE)) > 0
  ) {
    cli::cli_abort(c(
      "The folder {.path {path}} already exists and is not empty.",
      "i" = "Choose another folder with {.arg path}."
    ))
  }
  tryCatch(
    gert_clone(url = url, path = path, branch = branch, verbose = FALSE),
    error = function(e) explain_error(e, paste0("clone ", url))
  )
  cli::cli_alert_success("Downloaded {.url {url}} into {.path {path}}")
  invisible(path)
}

#' Tell Git who you are
#'
#' Every commit is signed with a name and email. `git.identity()` shows or sets
#' them. Set them once per computer; GitHub and GitLab use the email to link
#' commits to your account.
#'
#' @param name Your name, for example `"Ada Lovelace"`. Leave `NULL` to just
#'   look.
#' @param email Your email address. Leave `NULL` to just look.
#' @param global If `TRUE` (default), store the identity for every repository
#'   on this computer. If `FALSE`, store it for `repo` only.
#' @param repo Path to the repository (only used when `global = FALSE` or
#'   when looking).
#'
#' @return A list with `name` and `email`, invisibly when you set them.
#' @family setup
#' @export
#' @examples
#' repo <- git.sandbox()
#' git.identity(repo = repo)
#' git.identity("Ada Lovelace", "ada@example.com", global = FALSE, repo = repo)
git.identity <- function(name = NULL, email = NULL, global = TRUE, repo = ".") {
  if (is.null(name) && is.null(email)) {
    root <- tryCatch(gert::git_find(repo), error = function(e) NULL)
    cfg <- if (is.null(root)) {
      gert::git_config_global()
    } else {
      gert::git_config(repo = root)
    }
    get <- function(key) {
      rows <- cfg[cfg$name == key, , drop = FALSE]
      # Repository-level settings win over global ones
      if ("level" %in% names(rows)) {
        rows <- rows[order(rows$level != "local"), , drop = FALSE]
      }
      if (nrow(rows)) rows$value[[1]] else NA_character_
    }
    out <- list(name = get("user.name"), email = get("user.email"))
    if (is.na(out$name) || is.na(out$email)) {
      cli::cli_alert_warning("Git does not have your name and email yet.")
      cli::cli_alert_info(
        "Set them with {.code git.identity(\"Your Name\", \"you@example.com\")}."
      )
    } else {
      cli::cli_alert_info(
        "Commits are signed as {.strong {out$name}} <{out$email}>."
      )
    }
    return(invisible(out))
  }
  if (is.null(name) || is.null(email)) {
    cli::cli_abort("Supply both {.arg name} and {.arg email}.")
  }
  if (isTRUE(global)) {
    gert::git_config_global_set("user.name", name)
    gert::git_config_global_set("user.email", email)
    where <- "for every repository on this computer"
  } else {
    root <- repo_root(repo)
    gert::git_config_set("user.name", name, repo = root)
    gert::git_config_set("user.email", email, repo = root)
    where <- "for this repository only"
  }
  cli::cli_alert_success(
    "Commits will be signed as {.strong {name}} <{email}> {where}."
  )
  invisible(list(name = name, email = email))
}

#' Create a throwaway practice repository
#'
#' `git.sandbox()` builds a small repository in a temporary folder so you can
#' try commands (or run the examples in this documentation) without touching
#' real work. With `remote = TRUE` it also creates a local "remote" so
#' [git.push()] and [git.pull()] can be practiced without a GitHub account.
#'
#' @param remote If `TRUE`, create a bare repository to act as `origin` and
#'   push the first commit to it.
#'
#' @return The path to the new repository.
#' @family setup
#' @export
#' @examples
#' repo <- git.sandbox()
#' git.status(repo = repo)
git.sandbox <- function(remote = FALSE) {
  root <- tempfile("easygit-sandbox-")
  dir.create(root)
  root <- normalizePath(root, winslash = "/")
  quiet <- function(x) suppressMessages(x)
  quiet(git.init(root, branch = "main"))
  gert::git_config_set("user.name", "Easy Git", repo = root)
  gert::git_config_set("user.email", "easygit@example.com", repo = root)
  writeLines(
    c("# Practice project", "", "A sandbox created by easygit."),
    file.path(root, "README.md")
  )
  gert::git_add("README.md", repo = root)
  gert::git_commit("Start the practice project", repo = root)
  if (isTRUE(remote)) {
    bare <- tempfile("easygit-remote-")
    gert::git_init(bare, bare = TRUE)
    # Point the bare repo's default branch at "main" so clones check it out.
    git_cli(c("symbolic-ref", "HEAD", "refs/heads/main"), bare, ok_fail = TRUE)
    gert::git_remote_add(
      url = normalizePath(bare, winslash = "/"),
      name = "origin",
      repo = root
    )
    gert_push(
      remote = "origin",
      set_upstream = TRUE,
      verbose = FALSE,
      repo = root
    )
  }
  root
}

# "owner/name" (no scheme, not an existing local folder) becomes a full address
# on `host`, or on the one server the person is signed in to.
expand_shorthand <- function(url, host = NULL, call = rlang::caller_env()) {
  not_shorthand <- grepl("://|@|^[A-Za-z]:|^[./~]", url) ||
    dir.exists(url) ||
    !grepl("^[^/ ]+(/[^/ ]+)+$", url)
  if (not_shorthand) {
    return(url)
  }
  host <- clean_host(
    host %||% pick_auth_host(only_signed_in = TRUE, call = call)
  )
  paste0("https://", host, "/", sub("[.]git$", "", url), ".git")
}

# Cloud-synced folders (OneDrive, Dropbox, ...) fight with Git's own files.
warn_synced_folder <- function(path) {
  full <- normalizePath(path, winslash = "/", mustWork = FALSE)
  synced <- "OneDrive|Dropbox|Google Drive|GoogleDrive|iCloud|Box Sync"
  if (grepl(synced, full, ignore.case = TRUE)) {
    cli::cli_alert_warning(paste(
      "{.path {full}} looks like a cloud-synced folder.",
      "Syncing tools and Git both rewrite the files inside {.file .git},",
      "which can corrupt a repository. Keep repositories in a plain folder,",
      "and let GitHub or GitLab be the backup."
    ))
  }
  invisible()
}
