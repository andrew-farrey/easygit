#' Keep a fork current, and try out a teammate's request
#'
#' * `git.fork_sync()` brings the original project's new commits into your
#'   fork. Forks fall behind: the original keeps moving while your copy sits
#'   still. It adds an `upstream` remote for the original if you do not have
#'   one (found by asking the server), fetches, and fast-forwards your current
#'   branch. It never makes a merge commit; if your branch has its own commits
#'   it stops and explains, because the rule for forks is to keep `main` clean
#'   and do your own work on branches.
#' * `git.mr_checkout()` downloads someone's merge request (GitLab) or pull
#'   request (GitHub) as a local branch, so you can run and review the code.
#'   `git.pr_checkout()` is the same command with the GitHub name.
#'
#' @param id The request number (GitLab's `!12` and GitHub's `#12` are both
#'   `12`), or its exact title in quotes.
#' @param upstream Name of the remote for the original project.
#' @param push Also push the updated branch to your fork (`origin`).
#' @param confirm Set to `FALSE` to skip the confirmation question (scripts).
#' @param repo Path to the repository.
#' @param remote Remote that holds the requests (the project they were made
#'   on). `NULL` chooses as other commands do.
#'
#' @section Limits:
#' Running `git.mr_checkout()` again brings in the author's new commits. If you
#' have committed on that branch and the author has too, your branch is left as
#' it is and you are told how to combine them.
#'
#' `git.mr_checkout()` fetches the request's code; it does not set things up to
#' push *back into someone else's fork*. To suggest changes to a request, open
#' a new request against their branch, or comment on theirs.
#'
#' @return `git.fork_sync()` invisibly returns `TRUE` when the branch moved and
#'   `FALSE` when it was already current. `git.mr_checkout()` invisibly returns
#'   the new branch's name.
#' @family collaboration
#' @export
#' @examples
#' \dontrun{
#' git.fork_sync()
#' git.mr_checkout(12) # review merge request 12 locally
#' }
git.fork_sync <- function(
  upstream = "upstream",
  push = FALSE,
  confirm = TRUE,
  repo = "."
) {
  root <- repo_root(repo)
  info <- repo_info(root)
  if (is.na(info$branch)) {
    cli::cli_abort(
      "There are no commits here yet, so there is nothing to sync."
    )
  }
  check_nothing_pending(root, "sync")
  remotes <- gert::git_remote_list(repo = root)
  if (!upstream %in% remotes$name) {
    add_upstream_remote(root, info, remotes, upstream)
    remotes <- gert::git_remote_list(repo = root)
  }
  tryCatch(
    gert_fetch(remote = upstream, verbose = FALSE, repo = root),
    error = function(e) {
      explain_error(e, "check the original project for updates")
    }
  )
  target <- paste0(upstream, "/", info$branch)
  known <- gert::git_branch_list(local = FALSE, repo = root)$name
  if (!target %in% known) {
    cli::cli_abort(c(
      "The original project has no branch called {.field {info$branch}}.",
      "i" = "Switch to the branch you want to update (usually {.field main}) with {.code git.switch()}."
    ))
  }
  analysis <- gert::git_merge_analysis(target, repo = root)
  if ("up_to_date" %in% analysis) {
    cli::cli_alert_success(
      "{.field {info$branch}} already has everything {.field {upstream}} has."
    )
    return(invisible(FALSE))
  }
  if (!"fastforward" %in% analysis) {
    cli::cli_abort(c(
      "Your {.field {info$branch}} has commits of its own that {.field {upstream}} lacks, so it cannot simply catch up.",
      "i" = "In a fork, keep {.field main} identical to the original and do your own work on a branch.",
      "i" = "To combine anyway: {.code git.merge(\"{target}\")} or {.code git.rebase(\"{target}\")}.",
      "i" = "To make your copy match the original exactly (losing your commits): {.code git.reset(\"{target}\", mode = \"hard\")}."
    ))
  }
  behind <- gert::git_ahead_behind(
    upstream = target,
    ref = "HEAD",
    repo = root
  )$behind
  confirm_action(
    what = paste0(
      "move ",
      info$branch,
      " forward by ",
      behind,
      " commit",
      if (behind != 1) "s",
      " from ",
      upstream
    ),
    confirm = confirm
  )
  gert::git_merge(target, repo = root)
  cli::cli_alert_success(
    "Brought {behind} new commit{?s} from {.field {upstream}} into {.field {info$branch}}."
  )
  if (isTRUE(push)) {
    git.push(repo = root)
  } else if (!is.na(info$upstream)) {
    cli::cli_alert_info(
      "Your fork on the server is not updated yet. Run {.code git.push()}."
    )
  }
  invisible(TRUE)
}

# Ask the server who this project was forked from, and add that as `upstream`.
add_upstream_remote <- function(
  root,
  info,
  remotes,
  upstream,
  call = rlang::caller_env()
) {
  origin <- default_remote(info, remotes)
  ctx <- provider_context(root, origin, call = call)
  endpoint <- if (ctx$provider == "github") "/repos/" else "/projects/"
  rec <- api_call(ctx, paste0(endpoint, ctx$project_id), call = call)
  role <- project_role(rec, ctx$provider)
  if (role$role != "fork") {
    cli::cli_abort(
      c(
        "{.field {origin}} ({ctx$path}) is not a fork of anything, so there is no original project to sync with.",
        "i" = "If you know where the original lives, add it: {.code git.remote_add(\"<url>\", name = \"{upstream}\")}."
      ),
      call = call
    )
  }
  parent <- if (ctx$provider == "github") {
    pick(rec, "parent", "clone_url", .default = NA_character_)
  } else {
    pick(
      rec,
      "forked_from_project",
      "http_url_to_repo",
      .default = NA_character_
    )
  }
  if (is.na(parent)) {
    parent <- paste0("https://", ctx$authority, "/", role$fork_of, ".git")
  }
  gert::git_remote_add(url = parent, name = upstream, repo = root)
  cli::cli_alert_success(
    "Added remote {.field {upstream}} for the original project {.field {role$fork_of}}."
  )
  invisible(upstream)
}

ref_id <- function(root, ref) {
  tryCatch(
    gert::git_commit_id(ref, repo = root),
    error = function(e) NA_character_
  )
}

# Bring the checked-out request branch up to `latest`, but only when that
# cannot drop a commit of yours: you are behind it, or you have added nothing
# since the last download (the author may have rewritten theirs).
update_request_branch <- function(root, mine, latest, seen) {
  behind <- function(older, newer) {
    identical(older, newer) ||
      isTRUE(gert::git_commit_descendant_of(
        ancestor = older,
        ref = newer,
        repo = root
      ))
  }
  if (behind(latest, mine)) {
    return(invisible())
  }
  if (!behind(mine, latest) && !identical(mine, seen)) {
    cli::cli_alert_warning(
      "You have commits of your own on this branch and the author has changed theirs, so it was left as it is. To combine them: {.code git.merge(\"{latest}\")}."
    )
    return(invisible())
  }
  # --keep refuses, where a hard reset would overwrite files of yours
  if (git_available()) {
    git_cli(c("reset", "-q", "--keep", latest), root)
  } else {
    gert::git_branch_fast_forward(latest, repo = root)
  }
  invisible()
}

#' @rdname git.fork_sync
#' @export
git.mr_checkout <- function(id, remote = NULL, repo = ".") {
  root <- repo_root(repo)
  check_nothing_pending(root, "checkout")
  ctx <- provider_context(root, remote)
  id <- mr_target(ctx, id)$id
  remotes <- gert::git_remote_list(repo = root)
  name <- if (!is.null(remote) && remote %in% remotes$name) {
    remote
  } else {
    hit <- remotes$name[remotes$url == ctx$url]
    if (length(hit)) hit[1] else default_remote(repo_info(root), remotes)
  }
  gitlab <- ctx$provider == "gitlab"
  local_branch <- paste0(if (gitlab) "mr-" else "pr-", id)
  server_ref <- if (gitlab) {
    paste0("refs/merge-requests/", id, "/head")
  } else {
    paste0("refs/pull/", id, "/head")
  }
  noun <- if (gitlab) "merge request" else "pull request"
  # Download to a bookmark of our own, never straight onto the local branch,
  # which may hold your commits. The old bookmark says what you last had.
  bookmark <- paste0("refs/easygit/", local_branch)
  seen <- ref_id(root, bookmark)
  tryCatch(
    gert_fetch(
      remote = name,
      refspec = paste0("+", server_ref, ":", bookmark),
      verbose = FALSE,
      repo = root
    ),
    error = function(e) {
      cli::cli_abort(c(
        "Could not download {noun} {id} from {.field {name}}.",
        "x" = conditionMessage(e),
        "i" = "Check the number with {.code git.mr()}."
      ))
    }
  )
  latest <- ref_id(root, bookmark)
  if (is.na(latest)) {
    cli::cli_abort(c(
      "Could not download {noun} {id} from {.field {name}}: the server has no such request.",
      "i" = "Check the number with {.code git.mr()}."
    ))
  }
  mine <- ref_id(root, paste0("refs/heads/", local_branch))
  if (is.na(mine)) {
    gert::git_branch_create(
      local_branch,
      ref = latest,
      checkout = TRUE,
      repo = root
    )
  } else {
    gert::git_branch_checkout(local_branch, repo = root)
    update_request_branch(root, mine, latest, seen)
  }
  cli::cli_alert_success(
    "Checked out {noun} {id} as branch {.field {local_branch}}."
  )
  cli::cli_alert_info(
    "Go back with {.code git.switch(\"main\")}. Fetching again later refreshes it."
  )
  invisible(local_branch)
}

#' @rdname git.fork_sync
#' @export
git.pr_checkout <- git.mr_checkout
