#' Manage remotes, tracking and branch names
#'
#' Everyday tidying of how your repository is connected to GitHub or GitLab.
#'
#' * `git.remote_rename()` renames a remote. The convention in a fork is
#'   `"origin"` for your copy and `"upstream"` for the project you forked.
#' * `git.remote_set_url()` points a remote at a different address.
#' * `git.remote_protocol()` switches a remote between **HTTPS** (signs in with
#'   a token, works everywhere) and **SSH** (signs in with a key), keeping the
#'   same project.
#' * `git.remote_remove()` forgets a remote. The server's copy is untouched.
#' * `git.upstream()` shows which remote branch each local branch follows, or
#'   sets it. A branch with no upstream is why `git.pull()` says it does not
#'   know what to pull.
#' * `git.branch_rename()` renames a local branch, for example `master` to
#'   `main`.
#' * `git.default_branch()` shows or sets the name Git gives the first branch
#'   of every *new* repository on this computer (the modern default is
#'   `"main"`). [git.init()] follows it too, and starts on `"main"` when none
#'   is saved.
#'
#' @param name,old,new Names of remotes or branches.
#' @param url A repository address.
#' @param protocol `"https"` or `"ssh"`.
#' @param branch The local branch to look at or set. `NULL` means every branch
#'   (when looking) or the current one (when setting).
#' @param to The upstream, written `"remote/branch"` such as
#'   `"origin/main"`. `NULL` just looks.
#' @param server For `git.branch_rename()`: rename on the server as well.
#' @param confirm Set to `FALSE` to skip the confirmation question (scripts).
#' @param repo Path to the repository.
#'
#' @return `git.upstream()` returns a tibble with `branch`, `upstream`, `ahead`
#'   and `behind`. `git.default_branch()` returns the name. The others
#'   invisibly return the remote or branch name.
#' @section Renaming on the server:
#' `git.branch_rename()` renames on your computer only, unless you give
#' `server = TRUE`: then it also publishes the new name, moves the project's
#' default branch if the old name was the default, and deletes the old name from
#' the server. It stops before changing anything if the server has commits on
#' that branch that yours does not. People who cloned the project must update their copies. See also
#' [git.branch_delete_remote()].
#' @family collaboration
#' @export
#' @examples
#' repo <- git.sandbox()
#' git.remote_add("https://github.com/example/example.git", repo = repo)
#' git.remote_rename("origin", "upstream", repo = repo)
#' git.remote_protocol("upstream", "ssh", repo = repo) # only if you use SSH keys
#' git.remote(repo = repo)
git.remote_rename <- function(old, new, repo = ".") {
  root <- repo_root(repo)
  remotes <- gert::git_remote_list(repo = root)
  check_remote_name(old, remotes)
  if (
    !is.character(new) ||
      length(new) != 1 ||
      !nzchar(new) ||
      new %in% remotes$name
  ) {
    cli::cli_abort(
      "{.arg new} must be a name no remote has yet. Yours: {.val {remotes$name}}."
    )
  }
  git_cli(c("remote", "rename", old, new), root)
  cli::cli_alert_success("Renamed remote {.field {old}} to {.field {new}}.")
  invisible(new)
}

#' @rdname git.remote_rename
#' @export
git.remote_set_url <- function(name, url, repo = ".") {
  root <- repo_root(repo)
  remotes <- gert::git_remote_list(repo = root)
  check_remote_name(name, remotes)
  if (is.null(parse_remote_url(if (is.character(url)) url else ""))) {
    cli::cli_abort(
      "{.arg url} must be a repository address, e.g. {.val https://github.com/user/repo.git}."
    )
  }
  gert::git_remote_set_url(url, remote = name, repo = root)
  cli::cli_alert_success("Remote {.field {name}} now points to {.url {url}}.")
  invisible(name)
}

#' @rdname git.remote_rename
#' @export
git.remote_protocol <- function(
  name = "origin",
  protocol = c("https", "ssh"),
  repo = "."
) {
  protocol <- rlang::arg_match(protocol)
  root <- repo_root(repo)
  remotes <- gert::git_remote_list(repo = root)
  check_remote_name(name, remotes)
  url <- remotes$url[remotes$name == name]
  parsed <- if (grepl("://|@", url)) parse_remote_url(url) else NULL
  if (is.null(parsed)) {
    cli::cli_abort(c(
      "Remote {.field {name}} points to {.val {url}}, which is not a server address.",
      "i" = "A folder on a disk has no HTTPS or SSH form to switch to."
    ))
  }
  current <- if (parsed$scheme %in% c("http", "https")) "https" else "ssh"
  if (current == protocol) {
    cli::cli_alert_success(
      "Remote {.field {name}} already uses {toupper(protocol)}."
    )
    return(invisible(name))
  }
  new_url <- if (protocol == "https") {
    paste0("https://", parsed$host, "/", parsed$path, ".git")
  } else {
    paste0("git@", parsed$host, ":", parsed$path, ".git")
  }
  gert::git_remote_set_url(new_url, remote = name, repo = root)
  cli::cli_alert_success(
    "Remote {.field {name}} now uses {toupper(protocol)}: {.url {new_url}}"
  )
  if (protocol == "ssh") {
    cli::cli_alert_info(
      "SSH needs a key registered with the server: {.code git.auth(\"{parsed$host}\", method = \"ssh\")}."
    )
  } else {
    cli::cli_alert_info(
      "HTTPS needs a token: {.code git.auth(\"{parsed$host}\")}."
    )
  }
  invisible(name)
}

#' @rdname git.remote_rename
#' @export
git.remote_remove <- function(name, confirm = TRUE, repo = ".") {
  root <- repo_root(repo)
  remotes <- gert::git_remote_list(repo = root)
  check_remote_name(name, remotes)
  confirm_action(
    what = paste0(
      "forget the remote ",
      name,
      " (",
      remotes$url[remotes$name == name],
      "). Branches that follow it will stop knowing where to push. The server's copy is untouched"
    ),
    confirm = confirm
  )
  gert::git_remote_remove(name, repo = root)
  cli::cli_alert_success("Removed remote {.field {name}}.")
  invisible(name)
}

#' @rdname git.remote_rename
#' @export
git.upstream <- function(branch = NULL, to = NULL, repo = ".") {
  root <- repo_root(repo)
  if (!is.null(to)) {
    branch <- branch %||% repo_info(root)$branch
    if (is.na(branch)) {
      cli::cli_abort("There is no branch yet, because there are no commits.")
    }
    if (!is.character(to) || length(to) != 1 || !grepl("/", to)) {
      cli::cli_abort(c(
        "{.arg to} should look like {.val origin/main}.",
        "i" = "That is the remote's name, a slash, and its branch."
      ))
    }
    tryCatch(
      gert::git_branch_set_upstream(
        upstream = to,
        branch = branch,
        repo = root
      ),
      error = function(e) {
        cli::cli_abort(c(
          "Could not make {.field {branch}} follow {.field {to}}.",
          "x" = conditionMessage(e),
          "i" = "Has the remote branch been fetched? Try {.code git.fetch()} first (it downloads the server's latest branch list without touching your files)."
        ))
      }
    )
    cli::cli_alert_success("{.field {branch}} now follows {.field {to}}.")
  }
  br <- gert::git_branch_list(local = TRUE, repo = root)
  if (!is.null(branch)) {
    br <- br[br$name == branch, , drop = FALSE]
  }
  out <- tibble::tibble(
    branch = br$name,
    upstream = vapply(
      seq_len(nrow(br)),
      function(i) {
        up <- br$upstream[i]
        if (is.na(up)) NA_character_ else sub("^refs/remotes/", "", up)
      },
      character(1)
    ),
    ahead = NA_integer_,
    behind = NA_integer_
  )
  for (i in which(!is.na(br$upstream))) {
    ab <- tryCatch(
      gert::git_ahead_behind(
        upstream = br$upstream[i],
        ref = br$name[i],
        repo = root
      ),
      error = function(e) NULL
    )
    if (!is.null(ab)) {
      out$ahead[i] <- as.integer(ab$ahead)
      out$behind[i] <- as.integer(ab$behind)
    }
  }
  if (!is.null(to)) {
    return(invisible(out))
  }
  out
}

#' @rdname git.remote_rename
#' @export
git.branch_rename <- function(
  new,
  old = NULL,
  server = FALSE,
  confirm = TRUE,
  repo = "."
) {
  root <- repo_root(repo)
  info <- repo_info(root)
  old <- old %||% info$branch
  check_branch_name(new)
  if (is.na(old)) {
    cli::cli_abort(
      "There is no branch to rename yet, because there are no commits."
    )
  }
  local <- gert::git_branch_list(local = TRUE, repo = root)$name
  if (!old %in% local) {
    cli::cli_abort("There is no local branch called {.val {old}}.")
  }
  if (new %in% local) {
    cli::cli_abort("A branch called {.val {new}} already exists.")
  }
  target <- NULL
  if (isTRUE(server)) {
    remotes <- gert::git_remote_list(repo = root)
    if (nrow(remotes) == 0) {
      cli::cli_abort(
        "This repository has no remote, so there is no server copy to rename."
      )
    }
    target <- default_remote(info, remotes)
    tip <- server_tip_we_hold(root, target, old)
    confirm_action(
      what = paste0(
        "rename the branch ",
        old,
        " to ",
        new,
        " here AND on ",
        target,
        ": publish the new name, point the project's default branch at it if ",
        old,
        " was the default, then delete ",
        old,
        " from the server"
      ),
      details = "People who cloned the project will need to update their copies.",
      confirm = confirm
    )
  }
  gert::git_branch_move(old, new, repo = root)
  cli::cli_alert_success(
    "Renamed branch {.field {old}} to {.field {new}} on your computer."
  )
  if (isTRUE(server)) {
    rename_on_server(root, target, old, new, tip)
    return(invisible(new))
  }
  up <- gert::git_branch_list(local = TRUE, repo = root)
  if (!is.na(up$upstream[up$name == new])) {
    cli::cli_alert_info(
      "The remote still knows it as {.field {old}}. To rename it there too, use {.code git.branch_rename(server = TRUE)} (undo this rename first), or publish the new name with {.code git.push()}."
    )
  }
  invisible(new)
}

#' @rdname git.remote_rename
#' @export
git.default_branch <- function(name = NULL) {
  current <- global_default_branch()
  if (is.null(name)) {
    if (is.na(current)) {
      cli::cli_alert_info(
        "No default is set, so Git's own choice applies. Set one with {.code git.default_branch(\"main\")}."
      )
    }
    return(current)
  }
  check_branch_name(name)
  gert::git_config_global_set("init.defaultBranch", name)
  cli::cli_alert_success(
    "New repositories on this computer will start on {.field {name}}."
  )
  invisible(name)
}

# The branch name new repositories start on, from the global Git configuration,
# or NA when none is saved. libgit2 lists every key in lowercase and gert's
# single-key getter matches the case exactly, so asking for the usual spelling
# (init.defaultBranch) finds nothing. Read the list and compare ignoring case.
global_default_branch <- function() {
  cfg <- tryCatch(gert::git_config_global(), error = function(e) NULL)
  hit <- cfg$value[tolower(cfg$name) == "init.defaultbranch"]
  if (length(hit)) hit[[length(hit)]] else NA_character_
}

check_remote_name <- function(name, remotes, call = rlang::caller_env()) {
  if (!is.character(name) || length(name) != 1 || !name %in% remotes$name) {
    cli::cli_abort(
      c(
        "No remote called {.val {name}}.",
        "i" = if (nrow(remotes)) {
          "Yours: {.val {remotes$name}}."
        } else {
          "This repository has no remotes yet."
        }
      ),
      call = call
    )
  }
}
