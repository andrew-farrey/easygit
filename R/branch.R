#' Work on separate lines of development: branches
#'
#' A *branch* is a parallel copy of your work where you can experiment without
#' disturbing the main line. Branch names cannot contain spaces.
#'
#' * `git.branch()` lists branches (the one you are on is marked).
#' * `git.branch_new()` creates a branch and (by default) switches to it.
#' * `git.switch()` moves to another branch. Branches that only exist on the
#'   remote are downloaded and linked automatically.
#' * `git.branch_delete()` removes a local branch. Branches with unmerged work
#'   need `force = TRUE` *and* a double confirmation.
#'
#' Uncommitted changes travel with you when you switch. If they would be
#' overwritten, easygit stops and tells you to commit or stash first.
#'
#' @param name Branch name.
#' @param from Where to start the new branch. Defaults to where you are now.
#' @param switch Switch to the new branch after creating it.
#' @param remote Include branches that exist only on the remote.
#' @param force Delete a branch even if it has work that was never merged.
#' @param confirm Set to `FALSE` to skip confirmation questions (scripts).
#' @param repo Path to the repository.
#'
#' @return `git.branch()` returns a tibble with `name`, `current`, `local`,
#'   `upstream`, `updated` and `commit`. The other functions invisibly return
#'   the branch name.
#' @family branching
#' @export
#' @examples
#' repo <- git.sandbox()
#' git.branch_new("try-something", repo = repo)
#' git.branch(repo = repo)
#' git.switch("main", repo = repo)
git.branch <- function(remote = FALSE, repo = ".") {
  root <- repo_root(repo)
  info <- repo_info(root)
  br <- tibble::as_tibble(gert::git_branch_list(repo = root))
  if (!remote) {
    br <- br[br$local, , drop = FALSE]
  }
  out <- tibble::tibble(
    name = br$name,
    current = !is.na(info$branch) & br$name == info$branch,
    local = br$local,
    upstream = ifelse(
      is.na(br$upstream),
      NA_character_,
      sub("^refs/remotes/", "", br$upstream)
    ),
    updated = br$updated,
    commit = short_id(br$commit)
  )
  out <- out[order(!out$current, out$name), , drop = FALSE]
  structure(out, class = c("easygit_branches", class(out)))
}

#' @export
print.easygit_branches <- function(x, ...) {
  if (nrow(x) == 0) {
    cli::cat_line(cli::format_inline(
      "No branches yet. Make a first commit with {.code git.commit()}."
    ))
    return(invisible(x))
  }
  for (i in seq_len(nrow(x))) {
    marker <- if (x$current[i]) cli::col_green("*") else " "
    nm <- if (x$current[i]) cli::style_bold(x$name[i]) else x$name[i]
    up <- if (is.na(x$upstream[i])) {
      cli::col_silver("(local only)")
    } else {
      cli::col_silver(paste0("-> ", x$upstream[i]))
    }
    cli::cat_line(marker, " ", format(nm, width = 24), " ", up)
  }
  invisible(x)
}

check_branch_name <- function(name, call = rlang::caller_env()) {
  if (!is.character(name) || length(name) != 1 || !nzchar(name)) {
    cli::cli_abort(
      "Give the branch a name, e.g. {.val new-analysis}.",
      call = call
    )
  }
  if (grepl("[[:space:]~^:?*\\[\\\\]|\\.\\.|^[-/.]|[/.]$|@\\{", name)) {
    cli::cli_abort(
      c(
        "{.val {name}} is not a valid branch name.",
        "i" = "Use letters, numbers, dashes and slashes, with no spaces. For example {.val {gsub('[^A-Za-z0-9/_.-]+', '-', name)}}."
      ),
      call = call
    )
  }
  invisible(name)
}

#' @rdname git.branch
#' @export
git.branch_new <- function(name, from = "HEAD", switch = TRUE, repo = ".") {
  root <- repo_root(repo)
  if (missing(name)) {
    name <- NULL
  }
  check_branch_name(name)
  if (is.na(repo_info(root)$commit)) {
    cli::cli_abort(c(
      "You can't branch before the first commit.",
      "i" = "Run {.code git.commit(\"First commit\")} first."
    ))
  }
  existing <- gert::git_branch_list(local = TRUE, repo = root)$name
  if (name %in% existing) {
    cli::cli_abort(c(
      "A branch called {.val {name}} already exists.",
      "i" = "Move to it with {.code git.switch(\"{name}\")}."
    ))
  }
  tryCatch(
    gert::git_branch_create(name, ref = from, checkout = switch, repo = root),
    error = function(e) explain_error(e, paste0("create branch ", name))
  )
  if (switch) {
    cli::cli_alert_success("Created and switched to {.field {name}}.")
  } else {
    cli::cli_alert_success(
      "Created {.field {name}}. You are still on your previous branch."
    )
  }
  invisible(name)
}

#' @rdname git.branch
#' @export
git.switch <- function(name, repo = ".") {
  root <- repo_root(repo)
  if (missing(name)) {
    name <- NULL
  }
  check_branch_name(name)
  info <- repo_info(root)
  if (identical(info$branch, name)) {
    cli::cli_alert_info("You are already on {.field {name}}.")
    return(invisible(name))
  }
  br <- gert::git_branch_list(repo = root)
  carried <- has_tracked_changes(root)
  if (name %in% br$name[br$local]) {
    tryCatch(
      gert::git_branch_checkout(name, repo = root),
      error = function(e) explain_error(e, paste0("switch to ", name))
    )
  } else {
    remote_name <- paste0(
      if (is.na(info$remote)) "origin" else info$remote,
      "/",
      name
    )
    if (remote_name %in% br$name[!br$local]) {
      tryCatch(
        {
          gert::git_branch_create(
            name,
            ref = remote_name,
            checkout = TRUE,
            repo = root
          )
          gert::git_branch_set_upstream(remote_name, branch = name, repo = root)
        },
        error = function(e) explain_error(e, paste0("switch to ", name))
      )
      cli::cli_alert_info(
        "Downloaded {.field {name}} from {.field {remote_name}} and linked them."
      )
    } else {
      cli::cli_abort(c(
        "There is no branch called {.val {name}}.",
        "i" = "See what exists with {.code git.branch(remote = TRUE)}.",
        "i" = "Create it with {.code git.branch_new(\"{name}\")}."
      ))
    }
  }
  cli::cli_alert_success("Switched to {.field {name}}.")
  if (carried) {
    cli::cli_alert_info("Your uncommitted changes came with you.")
  }
  invisible(name)
}

#' @rdname git.branch
#' @export
git.branch_delete <- function(name, force = FALSE, confirm = TRUE, repo = ".") {
  root <- repo_root(repo)
  info <- repo_info(root)
  br <- gert::git_branch_list(local = TRUE, repo = root)
  if (!name %in% br$name) {
    cli::cli_abort("There is no local branch called {.val {name}}.")
  }
  if (identical(info$branch, name)) {
    cli::cli_abort(c(
      "You can't delete the branch you are standing on.",
      "i" = "Move away first with {.code git.switch(\"main\")}."
    ))
  }
  tip <- br$commit[br$name == name]
  merged <- isTRUE(tryCatch(
    gert::git_commit_descendant_of(ancestor = tip, ref = "HEAD", repo = root),
    error = function(e) FALSE
  )) ||
    identical(tip, info$commit)
  if (!merged && !force) {
    cli::cli_abort(c(
      "Branch {.val {name}} has commits that are not merged into {.field {info$branch}}. Deleting it would lose them.",
      "i" = "Merge it first with {.code git.merge(\"{name}\")}, or use {.code force = TRUE} to delete it anyway."
    ))
  }
  confirm_action(
    what = if (merged) {
      paste0("delete the branch '", name, "' (its work is already merged)")
    } else {
      paste0("delete the branch '", name, "' and LOSE its unmerged commits")
    },
    level = if (merged) 1L else 2L,
    confirm = confirm
  )
  gert::git_branch_delete(name, repo = root)
  cli::cli_alert_success(
    "Deleted branch {.field {name}}. It was at {.field {short_id(tip)}} if you need to find it again."
  )
  invisible(name)
}
