#' Merge requests (GitLab) and pull requests (GitHub)
#'
#' A *merge request* (GitLab) or *pull request* (GitHub) asks your team to
#' review a branch and merge it. These functions use one vocabulary for both;
#' `git.pr()` and friends are aliases for people who think in GitHub terms.
#'
#' * `git.mr()` lists them.
#' * `git.mr_show()` reads one: its description and the whole discussion
#'   (comments, reviews, and notes on particular files), oldest first.
#' * `git.mr_new()` opens one from your current branch. The branch must be
#'   pushed first.
#' * `git.mr_comment()` adds a comment to the discussion.
#' * `git.mr_ready()` marks a draft as ready for review.
#' * `git.mr_draft()` turns a request back into a draft (for example, to say
#'   "wait, I am not done"). It cannot be merged until it is ready again.
#' * `git.mr_merge()` merges one on the server.
#' * `git.mr_close()` closes one without merging.
#'
#' Opening, commenting, changing draft state, merging and closing affect other
#' people (they are notified, and a merge changes the target branch), so each
#' asks for confirmation. In scripts they refuse unless you pass
#' `confirm = FALSE`. Listing and reading change nothing.
#'
#' @section A request's life:
#' 1. **Push a branch**, then open a request from it with `git.mr_new()`. Add
#'    `draft = TRUE` while the work is unfinished.
#' 2. **A draft** says "not ready for review yet". Colleagues can look at it and
#'    CI runs on it, but the server refuses to merge a draft, which keeps
#'    half-finished work from being merged by accident.
#' 3. **When it is ready**, run `git.mr_ready()`. (On GitLab this removes the
#'    `Draft:` prefix from the title; on GitHub it uses the "ready for review"
#'    action.) Skip this step if you never made it a draft.
#' 4. **Changed your mind?** `git.mr_draft()` puts it back into draft while you
#'    rework it, and `git.mr_ready()` takes it out again.
#' 5. **Talk about it** with `git.mr_comment()`, and read the whole discussion,
#'    including reviewers' notes on particular files, with `git.mr_show()`.
#' 6. **Merge it** with `git.mr_merge()`, then `git.pull()` to bring the merged
#'    work into your own copy. Or close it with `git.mr_close()` if it is not
#'    wanted.
#'
#' @section Naming a request:
#' Every command that acts on one request takes its number (`git.mr()` shows
#' them) or its exact title in quotes, so merging is a single call:
#' `git.mr_merge("Add trend figure")`. A title is matched against the open
#' requests, ignoring case and a leading `Draft:`. If nothing matches, or more
#' than one request has that title, easygit stops and says so rather than guess,
#' because a wrong guess here would merge or close the wrong request.
#'
#' @param state Which to list: `"opened"` (default), `"merged"`, `"closed"` or
#'   `"all"`.
#' @param n How many to list.
#' @param title Title of the new request.
#' @param description Longer text for the request. Markdown is fine.
#' @param target Branch to merge *into*. `NULL` uses the project's default
#'   branch.
#' @param source Branch to merge *from*. `NULL` uses the branch you are on.
#' @param draft Open the request as a draft (work in progress) that cannot be
#'   merged until you run `git.mr_ready()`.
#' @param id The request number (GitLab's `!12` is `12`; GitHub's `#12` is
#'   `12`), or its exact title in quotes. See "Naming a request".
#' @param body The comment's text. Markdown is fine.
#' @param system For `git.mr_show()` on GitLab: also include the server's
#'   automatic notes ("added 2 commits", "marked as draft"). The default shows
#'   only what people wrote.
#' @param squash Combine the request's commits into one when merging.
#' @param delete_branch Delete the source branch on the server after merging.
#'   On GitHub, easygit only deletes a branch that lives in the same project;
#'   a pull request from a fork keeps its branch, which belongs to the fork's
#'   owner. If the delete is refused (a protected branch, say), the merge still
#'   stands and easygit says so.
#' @param confirm Set to `FALSE` to skip the confirmation question (scripts).
#' @param repo Path to the repository.
#' @param remote Remote name, or a project address such as
#'   `"https://git.mycompany.com/team/project"`.
#'
#' @return `git.mr()` returns a tibble with `id`, `title`, `state`, `source`,
#'   `target`, `author`, `draft`, `created`, `url` and the provider's full
#'   record in `raw`. `git.mr_show()` returns the discussion as a tibble with
#'   one row per entry: the description first (`kind` is `"description"`), then
#'   `"comment"`, `"review"` (GitHub) or `"inline"` (a note on a file, named in
#'   `file`), with `author`, `created` and `body`. The request's own details
#'   are in its `request` attribute. The others invisibly return the affected
#'   request as a one-row tibble.
#' @family CI/CD
#' @export
#' @examples
#' \dontrun{
#' git.mr()
#' git.push()
#'
#' # Open a request, merge it by its title, then bring the result home
#' git.mr_new("Add trend figure", description = "Closes the plotting task.")
#' git.mr_merge("Add trend figure")
#' git.pull()
#'
#' # Or open it as a draft first, and mark it ready when it is
#' git.mr_new("Add trend figure", draft = TRUE)
#' git.mr_ready("Add trend figure")
#' git.mr_merge(12, squash = TRUE)   # by number, combining the commits
#'
#' # Read and join the discussion, or take a request back into draft
#' git.mr_show(12)
#' git.mr_comment(12, "Rebased on main; ready for another look.")
#' git.mr_draft(12)
#' }
git.mr <- function(
  state = c("opened", "merged", "closed", "all"),
  n = 20,
  repo = ".",
  remote = NULL
) {
  state <- rlang::arg_match(state)
  ctx <- provider_context(repo, remote)
  mr_list(ctx, state, n)
}

mr_list <- function(ctx, state = "opened", n = 20, call = rlang::caller_env()) {
  if (ctx$provider == "gitlab") {
    items <- api_list(
      ctx,
      paste0("/projects/", ctx$project_id, "/merge_requests"),
      query = list(state = state, order_by = "created_at", sort = "desc"),
      n = n
    )
    out <- tibble::tibble(
      id = pick_num(items, "iid"),
      title = pick_chr(items, "title"),
      state = pick_chr(items, "state"),
      source = pick_chr(items, "source_branch"),
      target = pick_chr(items, "target_branch"),
      author = pick_chr(items, "author", "username"),
      draft = pick_lgl(items, "draft"),
      created = as_time(pick_chr(items, "created_at")),
      url = pick_chr(items, "web_url")
    )
  } else {
    items <- gh_pr_items(ctx, state, n, call)
    merged <- !is.na(pick_chr(items, "merged_at"))
    st <- ifelse(
      merged,
      "merged",
      ifelse(pick_chr(items, "state") == "open", "opened", "closed")
    )
    out <- tibble::tibble(
      id = pick_num(items, "number"),
      title = pick_chr(items, "title"),
      state = st,
      source = pick_chr(items, "head", "ref"),
      target = pick_chr(items, "base", "ref"),
      author = pick_chr(items, "user", "login"),
      draft = pick_lgl(items, "draft"),
      created = as_time(pick_chr(items, "created_at")),
      url = pick_chr(items, "html_url")
    )
  }
  out$draft[is.na(out$draft)] <- FALSE
  out$provider <- rep(ctx$provider, nrow(out))
  out$raw <- if (nrow(out) == length(items)) {
    items
  } else {
    items[seq_len(nrow(out))]
  }
  structure(out, class = c("easygit_mr", class(out)))
}

# GitHub's API cannot ask for "merged pull requests" directly: merged ones sit
# inside state = "closed". So fetch closed PRs page by page, keeping only the
# ones that match the requested state, until `n` have been collected (or the
# project has no more).
gh_pr_items <- function(ctx, state, n, call) {
  gh_state <- switch(
    state,
    opened = "open",
    merged = "closed",
    closed = "closed",
    all = "all"
  )
  qualifies <- function(p) {
    is_merged <- !is.na(pick(p, "merged_at", .default = NA_character_))
    is_open <- identical(
      as.character(pick(p, "state", .default = NA_character_)),
      "open"
    )
    switch(
      state,
      opened = is_open,
      merged = is_merged,
      closed = !is_merged && !is_open,
      all = TRUE
    )
  }
  items <- list()
  page <- 1L
  while (length(items) < n && page <= 10L) {
    batch <- api_call(
      ctx,
      paste0("/repos/", ctx$project_id, "/pulls"),
      query = list(
        state = gh_state,
        sort = "created",
        direction = "desc",
        per_page = 100L,
        page = page
      ),
      call = call
    )
    items <- c(items, Filter(qualifies, batch))
    if (length(batch) < 100L) {
      break
    }
    page <- page + 1L
  }
  utils::head(items, n)
}

#' @export
print.easygit_mr <- function(x, ...) {
  if (nrow(x) == 0) {
    cli::cat_line("No requests found.")
    return(invisible(x))
  }
  prefix <- if (x$provider[1] == "gitlab") "!" else "#"
  for (i in seq_len(nrow(x))) {
    state_col <- switch(
      x$state[i],
      opened = cli::col_green,
      merged = cli::col_magenta,
      cli::col_silver
    )
    cli::cat_line(
      format(paste0(prefix, format(x$id[i], scientific = FALSE)), width = 6),
      " ",
      state_col(format(x$state[i], width = 7)),
      " ",
      if (x$draft[i]) cli::col_silver("[draft] "),
      x$title[i],
      cli::col_silver(paste0(
        "  (",
        x$source[i],
        " -> ",
        x$target[i],
        ", ",
        x$author[i],
        ")"
      ))
    )
  }
  invisible(x)
}

#' @rdname git.mr
#' @export
git.mr_new <- function(
  title,
  description = "",
  target = NULL,
  source = NULL,
  draft = FALSE,
  confirm = TRUE,
  repo = ".",
  remote = NULL
) {
  if (
    missing(title) ||
      !is.character(title) ||
      length(title) != 1 ||
      !nzchar(trimws(title))
  ) {
    cli::cli_abort(c(
      "A request needs a title.",
      "i" = "Try {.code git.mr_new(\"Add trend figure\")}."
    ))
  }
  ctx <- provider_context(repo, remote)
  source <- source %||% (if (is.na(ctx$branch)) NULL else ctx$branch)
  if (is.null(source)) {
    cli::cli_abort("Say which branch to merge from with {.arg source}.")
  }
  if (!is.null(ctx$root) && identical(source, ctx$branch)) {
    info <- repo_info(ctx$root)
    if (is.na(info$upstream)) {
      cli::cli_abort(c(
        "Branch {.field {source}} is not on the server yet, so a request cannot be opened from it.",
        "i" = "Publish it first with {.code git.push()}."
      ))
    }
    ab <- ahead_behind(ctx$root)
    if (!is.na(ab[["ahead"]]) && ab[["ahead"]] > 0) {
      cli::cli_warn(
        "{ab[['ahead']]} local commit{?s} on {.field {source}} {?is/are} not pushed, so the request will not include {?it/them}. Run {.code git.push()} first."
      )
    }
  }
  if (is.null(target)) {
    target <- git.project(repo, remote)$default_branch
  }
  if (identical(source, target)) {
    cli::cli_abort(
      "Source and target are both {.field {source}}. Switch to a feature branch first with {.code git.branch_new()}."
    )
  }
  noun <- if (ctx$provider == "gitlab") "merge request" else "pull request"
  confirm_action(
    what = paste0(
      "open a ",
      noun,
      " on ",
      ctx$path,
      ": ",
      source,
      " -> ",
      target,
      " (reviewers are notified)"
    ),
    details = title,
    confirm = confirm
  )
  if (ctx$provider == "gitlab") {
    body <- list(
      source_branch = source,
      target_branch = target,
      title = if (draft) paste0("Draft: ", title) else title,
      description = description
    )
    rec <- api_call(
      ctx,
      paste0("/projects/", ctx$project_id, "/merge_requests"),
      method = "POST",
      body = body
    )
    id <- pick(rec, "iid")
    url <- pick(rec, "web_url", .default = NA_character_)
  } else {
    body <- list(
      title = title,
      head = source,
      base = target,
      body = description,
      draft = draft
    )
    rec <- api_call(
      ctx,
      paste0("/repos/", ctx$project_id, "/pulls"),
      method = "POST",
      body = body
    )
    id <- pick(rec, "number")
    url <- pick(rec, "html_url", .default = NA_character_)
  }
  cli::cli_alert_success("Opened {noun} {id}: {.url {url}}")
  invisible(tibble::tibble(
    id = id,
    title = title,
    source = source,
    target = target,
    url = url,
    provider = ctx$provider,
    raw = list(rec)
  ))
}

#' @rdname git.mr
#' @export
git.mr_merge <- function(
  id,
  squash = FALSE,
  delete_branch = FALSE,
  confirm = TRUE,
  repo = ".",
  remote = NULL
) {
  ctx <- provider_context(repo, remote)
  target <- mr_target(ctx, id, need_row = TRUE)
  id <- target$id
  row <- target$row
  noun <- if (ctx$provider == "gitlab") "merge request" else "pull request"
  if (!is.null(row) && isTRUE(row$draft)) {
    ready <- paste0("git.mr_ready(", id, ")")
    cli::cli_abort(c(
      "This {noun} ({.val {row$title}}) is a draft, and {provider_name(ctx$provider)} will not merge a draft.",
      "i" = "A draft means \"not ready for review yet\". When it is, run {.code {ready}}, then merge again."
    ))
  }
  gitlab <- ctx$provider == "gitlab"
  path <- paste0(
    if (gitlab) "/projects/" else "/repos/",
    ctx$project_id,
    if (gitlab) "/merge_requests/" else "/pulls/",
    id
  )
  # Ask the server whether it will take the merge before asking the person to
  # confirm it, so a doomed merge is explained instead of failing after a "y".
  current <- api_call(ctx, path)
  mr_check_mergeable(ctx, current, id)
  # On GitHub easygit deletes the branch itself, so make sure it is this
  # project's own branch: a pull request from a fork has its branch in the
  # fork, and a same-named branch here belongs to someone else.
  gh_branch <- if (!gitlab && delete_branch) {
    github_deletable_head(current)
  }
  confirm_action(
    what = paste0(
      "merge the branch of ",
      noun,
      " ",
      id,
      " into its target branch in ",
      ctx$path,
      if (squash) " (squashing its commits)",
      if (delete_branch && gitlab) ", then delete its source branch",
      if (!is.null(gh_branch$ref)) {
        paste0(", then delete its branch ", gh_branch$ref, " from the server")
      }
    ),
    details = row$title %||% pick(current, "title", .default = NULL),
    confirm = confirm
  )
  if (gitlab) {
    # Say which commit is being merged. Some servers require it (a group setting
    # called "require SHA for merge"), and it is a safeguard anyway: if someone
    # pushed to the branch after you reviewed it, the merge is refused instead of
    # taking in changes nobody looked at.
    body <- list(squash = squash, should_remove_source_branch = delete_branch)
    sha <- pick(current, "sha", .default = NULL) %||%
      (if (!is.null(row)) pick(row$raw[[1]], "sha", .default = NULL))
    if (is.character(sha) && length(sha) == 1 && !is.na(sha)) {
      body$sha <- sha
    }
    rec <- mr_put_merge(ctx, paste0(path, "/merge"), body, path, id)
  } else {
    body <- list(merge_method = if (squash) "squash" else "merge")
    # As for GitLab: refuse if someone pushed after you were asked
    body$sha <- pick(current, "head", "sha", .default = NULL)
    rec <- mr_put_merge(ctx, paste0(path, "/merge"), body, path, id)
  }
  cli::cli_alert_success(
    "Merged {noun} {id}. Run {.code git.pull()} to bring it into your copy."
  )
  if (!gitlab && delete_branch) {
    if (is.null(gh_branch$ref)) {
      cli::cli_alert_info(
        "Left its branch alone: {gh_branch$why}"
      )
    } else {
      github_delete_head(ctx, gh_branch$ref)
    }
  }
  invisible(tibble::tibble(id = id, provider = ctx$provider, raw = list(rec)))
}

# Servers answer a merge they will not do with a bare 405 ("Method Not Allowed")
# or 406 / 409 / 422. Read the request's own state to say why, in plain words.
mr_put_merge <- function(
  ctx,
  endpoint,
  body,
  path,
  id,
  call = rlang::caller_env()
) {
  tryCatch(
    api_call(ctx, endpoint, method = "PUT", body = body),
    error = function(e) {
      msg <- rlang::cnd_message(e)
      if (grepl("HTTP 409", msg)) {
        cli::cli_abort(
          c(
            "The branch changed on the server after easygit looked at it, so nothing was merged.",
            "i" = "See what is new with {.code git.mr_show({id})}, then run the merge again."
          ),
          call = call
        )
      }
      if (grepl("HTTP (405|406|422)", msg)) {
        mr_check_mergeable(ctx, api_call(ctx, path), id, call = call)
      }
      rlang::cnd_signal(e)
    }
  )
}

# Stop with a plain explanation when the server's own record says the request
# cannot be merged right now. Does nothing when nothing stands in the way, or
# when the server has not worked it out yet (the merge call then decides).
mr_check_mergeable <- function(ctx, rec, id, call = rlang::caller_env()) {
  gitlab <- ctx$provider == "gitlab"
  noun <- if (gitlab) "merge request" else "pull request"
  name <- provider_name(ctx$provider)
  source <- if (gitlab) {
    pick(rec, "source_branch", .default = "your branch")
  } else {
    pick(rec, "head", "ref", .default = "your branch")
  }
  target <- if (gitlab) {
    pick(rec, "target_branch", .default = "the target branch")
  } else {
    pick(rec, "base", "ref", .default = "the target branch")
  }
  fix_conflicts <- c(
    "i" = "Catch your branch up on your computer: {.code git.switch(\"{source}\")} (if you are not on it), then {.code git.update(\"{target}\")}.",
    "i" = "Settle the clashes with {.code git.resolve()} (it asks which version to keep), then {.code git.continue()} to finish the catch-up and {.code git.push()} to share it.",
    "i" = "Then merge again with {.code git.mr_merge({id})}."
  )
  if (gitlab) {
    status <- as.character(pick(rec, "detailed_merge_status", .default = ""))
    if (
      isTRUE(pick(rec, "has_conflicts", .default = FALSE)) ||
        status == "conflict"
    ) {
      cli::cli_abort(
        c(
          "This {noun} has conflicts with {.field {target}}, so {name} will not merge it.",
          "x" = "Someone changed the same lines on both branches.",
          fix_conflicts
        ),
        call = call
      )
    }
    reason <- switch(
      status,
      not_open = "It is not open any more (it may already be merged or closed).",
      need_rebase = "The project only allows fast-forward merges, so {.field {source}} must first be rebased onto {.field {target}}. Run {.code git.switch(\"{source}\")}, {.code git.pull(rebase = TRUE)} after updating {.field {target}}, then {.code git.push()}.",
      ci_must_pass = "The project requires the pipeline to pass first. Check it with {.code git.ci.status()}, and fix failures with {.code git.ci.errors()}.",
      ci_still_running = "The pipeline is still running. Wait for it with {.code git.ci.status()}.",
      discussions_not_resolved = "Every discussion on it must be resolved first. Resolve them on the website ({.code git.mr_show({id})} lists them).",
      not_approved = "It needs approval from a reviewer first.",
      requested_changes = "A reviewer asked for changes. Look with {.code git.mr_show({id})}.",
      blocked_status = "Another request or setting blocks it. Open it on the website to see which: {.code git.browse(\"mrs\")}.",
      NULL
    )
    if (!is.null(reason)) {
      cli::cli_abort(
        c("{name} will not merge this {noun} yet.", "x" = reason),
        call = call
      )
    }
    return(invisible(NULL))
  }
  state <- as.character(pick(rec, "mergeable_state", .default = ""))
  if (identical(state, "dirty")) {
    cli::cli_abort(
      c(
        "This {noun} has conflicts with {.field {target}}, so {name} will not merge it.",
        "x" = "Someone changed the same lines on both branches.",
        fix_conflicts
      ),
      call = call
    )
  }
  reason <- switch(
    state,
    blocked = "A required review or check has not passed yet. Look with {.code git.mr_show({id})} and {.code git.ci.status()}.",
    behind = "The branch is behind {.field {target}} and the project requires it to be up to date. Run {.code git.pull()} on {.field {source}}, then {.code git.push()}.",
    NULL
  )
  if (!is.null(reason)) {
    cli::cli_abort(
      c("{name} will not merge this {noun} yet.", "x" = reason),
      call = call
    )
  }
  invisible(NULL)
}

#' @rdname git.mr
#' @export
git.mr_close <- function(id, confirm = TRUE, repo = ".", remote = NULL) {
  ctx <- provider_context(repo, remote)
  target <- mr_target(ctx, id)
  id <- target$id
  noun <- if (ctx$provider == "gitlab") "merge request" else "pull request"
  confirm_action(
    what = paste0("close ", noun, " ", id, " without merging it"),
    details = target$row$title,
    confirm = confirm
  )
  if (ctx$provider == "gitlab") {
    rec <- api_call(
      ctx,
      paste0("/projects/", ctx$project_id, "/merge_requests/", id),
      method = "PUT",
      body = list(state_event = "close")
    )
  } else {
    rec <- api_call(
      ctx,
      paste0("/repos/", ctx$project_id, "/pulls/", id),
      method = "PATCH",
      body = list(state = "closed")
    )
  }
  cli::cli_alert_success("Closed {noun} {id}.")
  invisible(tibble::tibble(id = id, provider = ctx$provider, raw = list(rec)))
}

#' @rdname git.mr
#' @export
git.mr_ready <- function(id, confirm = TRUE, repo = ".", remote = NULL) {
  ctx <- provider_context(repo, remote)
  target <- mr_target(ctx, id)
  mr_set_draft(ctx, target$id, to_draft = FALSE, confirm = confirm)
}

#' @rdname git.mr
#' @export
git.mr_draft <- function(id, confirm = TRUE, repo = ".", remote = NULL) {
  ctx <- provider_context(repo, remote)
  target <- mr_target(ctx, id)
  mr_set_draft(ctx, target$id, to_draft = TRUE, confirm = confirm)
}

# Draft state is a title prefix on GitLab and a flag on GitHub, and GitHub's REST
# API cannot change the flag in either direction: only GraphQL can.
mr_set_draft <- function(
  ctx,
  id,
  to_draft,
  confirm,
  call = rlang::caller_env()
) {
  noun <- if (ctx$provider == "gitlab") "merge request" else "pull request"
  gitlab <- ctx$provider == "gitlab"
  path <- paste0(
    if (gitlab) "/projects/" else "/repos/",
    ctx$project_id,
    if (gitlab) "/merge_requests/" else "/pulls/",
    id
  )
  rec <- api_call(ctx, path)
  title <- pick(rec, "title", .default = "")
  is_draft <- if (gitlab) {
    mr_is_draft_title(title) || isTRUE(pick(rec, "draft", .default = FALSE))
  } else {
    isTRUE(pick(rec, "draft", .default = FALSE))
  }
  if (identical(is_draft, to_draft)) {
    cli::cli_alert_info(
      if (to_draft) {
        "This {noun} ({.val {title}}) is already a draft."
      } else {
        "This {noun} ({.val {title}}) is already ready for review."
      }
    )
    return(invisible(tibble::tibble(
      id = id,
      provider = ctx$provider,
      raw = list(rec)
    )))
  }
  confirm_action(
    what = paste0(
      if (to_draft) "turn " else "mark ",
      noun,
      " ",
      id,
      if (to_draft) " back into a draft in " else " as ready for review in ",
      ctx$path,
      if (to_draft) {
        " (it cannot be merged until it is ready again)"
      } else {
        " (reviewers are notified)"
      }
    ),
    details = title,
    confirm = confirm
  )
  if (gitlab) {
    rec <- api_call(
      ctx,
      path,
      method = "PUT",
      body = list(
        title = if (to_draft) paste("Draft:", title) else mr_strip_draft(title)
      )
    )
    if (!identical(isTRUE(pick(rec, "draft", .default = FALSE)), to_draft)) {
      cli::cli_abort(
        c(
          if (to_draft) {
            "The title was changed, but {provider_name(ctx$provider)} does not treat this {noun} as a draft."
          } else {
            "The title was changed, but {provider_name(ctx$provider)} still treats this {noun} as a draft."
          },
          "i" = "Change it on the website: {.emph Mark as ready} or {.emph Convert to draft}."
        ),
        call = call
      )
    }
  } else {
    gql <- ctx
    gql$api <- sub("/v3$", "", ctx$api)
    mutation <- if (to_draft) {
      "convertPullRequestToDraft"
    } else {
      "markPullRequestReadyForReview"
    }
    res <- api_call(
      gql,
      "/graphql",
      method = "POST",
      body = list(
        query = paste0(
          "mutation($id: ID!) { ",
          mutation,
          "(input: {pullRequestId: $id}) { pullRequest { isDraft } } }"
        ),
        variables = list(id = pick(rec, "node_id"))
      )
    )
    problems <- pick(res, "errors", .default = NULL)
    if (length(problems)) {
      msg <- paste(
        vapply(
          problems,
          function(p) {
            as.character(pick(p, "message", .default = "unknown error"))
          },
          character(1)
        ),
        collapse = "; "
      )
      cli::cli_abort(
        c(
          if (to_draft) {
            "GitHub would not turn {noun} {id} back into a draft."
          } else {
            "GitHub would not mark {noun} {id} as ready."
          },
          "x" = "{msg}"
        ),
        call = call
      )
    }
    rec <- res
  }
  if (to_draft) {
    cli::cli_alert_success(
      "Turned {noun} {id} back into a draft. Mark it ready with {.code git.mr_ready({id})}."
    )
  } else {
    cli::cli_alert_success(
      "Marked {noun} {id} as ready for review. Merge it with {.code git.mr_merge({id})}."
    )
  }
  invisible(tibble::tibble(id = id, provider = ctx$provider, raw = list(rec)))
}

#' @rdname git.mr
#' @export
git.mr_comment <- function(
  id,
  body,
  confirm = TRUE,
  repo = ".",
  remote = NULL
) {
  if (
    missing(body) ||
      !is.character(body) ||
      length(body) != 1 ||
      !nzchar(trimws(body))
  ) {
    cli::cli_abort(c(
      "A comment needs some text.",
      "i" = "Try {.code git.mr_comment(12, \"Looks good to me.\")}."
    ))
  }
  ctx <- provider_context(repo, remote)
  target <- mr_target(ctx, id)
  id <- target$id
  noun <- if (ctx$provider == "gitlab") "merge request" else "pull request"
  confirm_action(
    what = paste0(
      "post a comment on ",
      noun,
      " ",
      id,
      " of ",
      ctx$path,
      " (others are notified)"
    ),
    details = body,
    confirm = confirm
  )
  # GitHub keeps a pull request's conversation on its issue.
  rec <- if (ctx$provider == "gitlab") {
    api_call(
      ctx,
      paste0("/projects/", ctx$project_id, "/merge_requests/", id, "/notes"),
      method = "POST",
      body = list(body = body)
    )
  } else {
    api_call(
      ctx,
      paste0("/repos/", ctx$project_id, "/issues/", id, "/comments"),
      method = "POST",
      body = list(body = body)
    )
  }
  cli::cli_alert_success("Commented on {noun} {id}.")
  invisible(tibble::tibble(id = id, provider = ctx$provider, raw = list(rec)))
}

#' @rdname git.mr
#' @export
git.mr_show <- function(id, system = FALSE, repo = ".", remote = NULL) {
  ctx <- provider_context(repo, remote)
  id <- mr_target(ctx, id)$id
  gitlab <- ctx$provider == "gitlab"
  base <- paste0(
    if (gitlab) "/projects/" else "/repos/",
    ctx$project_id,
    if (gitlab) "/merge_requests/" else "/pulls/",
    id
  )
  rec <- api_call(ctx, base)
  author_key <- if (gitlab) c("author", "username") else c("user", "login")
  head <- thread_entry(
    "description",
    pick(rec, author_key[1], author_key[2]),
    pick(rec, "created_at"),
    pick(rec, if (gitlab) "description" else "body", .default = "")
  )
  entries <- if (gitlab) {
    notes <- api_list(
      ctx,
      paste0(base, "/notes"),
      query = list(sort = "asc", order_by = "created_at"),
      n = 500L
    )
    lapply(notes, function(x) {
      kind <- if (isTRUE(pick(x, "system", .default = FALSE))) {
        "system"
      } else if (identical(pick(x, "type", .default = ""), "DiffNote")) {
        "inline"
      } else {
        "comment"
      }
      thread_entry(
        kind,
        pick(x, "author", "username"),
        pick(x, "created_at"),
        pick(x, "body", .default = ""),
        file = pick(x, "position", "new_path", .default = NA_character_)
      )
    })
  } else {
    talk <- api_list(
      ctx,
      paste0("/repos/", ctx$project_id, "/issues/", id, "/comments"),
      n = 500L
    )
    reviews <- api_list(ctx, paste0(base, "/reviews"), n = 500L)
    inline <- api_list(ctx, paste0(base, "/comments"), n = 500L)
    c(
      lapply(talk, function(x) {
        thread_entry(
          "comment",
          pick(x, "user", "login"),
          pick(x, "created_at"),
          pick(x, "body", .default = "")
        )
      }),
      lapply(reviews, function(x) {
        state <- tolower(as.character(pick(x, "state", .default = "")))
        body <- as.character(pick(x, "body", .default = ""))
        if (state %in% c("pending", "commented") && !nzchar(body)) {
          return(NULL)
        }
        thread_entry(
          "review",
          pick(x, "user", "login"),
          pick(x, "submitted_at", .default = pick(x, "created_at")),
          paste0(
            "[",
            gsub("_", " ", state),
            "]",
            if (nzchar(body)) paste0(" ", body)
          )
        )
      }),
      lapply(inline, function(x) {
        thread_entry(
          "inline",
          pick(x, "user", "login"),
          pick(x, "created_at"),
          pick(x, "body", .default = ""),
          file = pick(x, "path", .default = NA_character_)
        )
      })
    )
  }
  entries <- Filter(Negate(is.null), entries)
  if (!system) {
    entries <- Filter(\(e) e$kind != "system", entries)
  }
  thread <- thread_table(head, entries)
  title <- pick(rec, "title", .default = NA_character_)
  draft <- if (gitlab) {
    mr_is_draft_title(title) || isTRUE(pick(rec, "draft", .default = FALSE))
  } else {
    isTRUE(pick(rec, "draft", .default = FALSE))
  }
  state <- if (gitlab) {
    as.character(pick(rec, "state", .default = "opened"))
  } else if (!is.na(pick(rec, "merged_at", .default = NA))) {
    "merged"
  } else if (identical(pick(rec, "state", .default = "open"), "open")) {
    "opened"
  } else {
    "closed"
  }
  structure(
    thread,
    class = c("easygit_thread", class(thread)),
    request = list(
      id = id,
      sigil = if (gitlab) "!" else "#",
      title = title,
      state = state,
      draft = draft,
      branches = paste(
        pick(
          rec,
          if (gitlab) "source_branch" else "head",
          if (!gitlab) "ref",
          .default = "?"
        ),
        "->",
        pick(
          rec,
          if (gitlab) "target_branch" else "base",
          if (!gitlab) "ref",
          .default = "?"
        )
      ),
      labels = thread_labels(rec, gitlab),
      url = pick(
        rec,
        if (gitlab) "web_url" else "html_url",
        .default = NA_character_
      ),
      hint = paste0("git.mr_comment(", id, ", \"...\")"),
      provider = ctx$provider
    )
  )
}

mr_check_id <- function(id, call = rlang::caller_env()) {
  if (
    missing(id) || !is.numeric(id) || length(id) != 1 || is.na(id) || id < 1
  ) {
    cli::cli_abort(
      c(
        "Give the request number, e.g. {.code git.mr_merge(12)}, or its exact title.",
        "i" = "List them with {.code git.mr()}."
      ),
      call = call
    )
  }
}

# A request can be named by its number or by its exact title, so merging does
# not need a separate lookup. A title is matched against the open requests
# (ignoring case and a leading "Draft:"), and only an unambiguous match is used:
# when merging or closing, guessing wrong would be costly.
mr_clean_title <- function(x) {
  tolower(mr_strip_draft(x))
}

# GitLab marks a draft by a prefix on the title: "Draft:", "[Draft]", "(Draft)",
# "Draft - " or "Draft " (and the older "WIP" forms). Removing the prefix marks
# it ready.
.mr_draft_prefix <- paste0(
  "^[[:space:]]*(\\[(draft|wip)\\]|\\((draft|wip)\\)|(draft|wip):|",
  "(draft|wip)[[:space:]]+(-[[:space:]]+)?)[[:space:]]*"
)

mr_is_draft_title <- function(x) {
  grepl(.mr_draft_prefix, x, ignore.case = TRUE)
}

mr_strip_draft <- function(x) {
  trimws(sub(.mr_draft_prefix, "", x, ignore.case = TRUE))
}

mr_by_title <- function(ctx, title, call = rlang::caller_env()) {
  noun <- if (ctx$provider == "gitlab") "merge request" else "pull request"
  open <- mr_list(ctx, "opened", n = 100)
  hit <- which(mr_clean_title(open$title) == mr_clean_title(title))
  if (length(hit) == 0) {
    cli::cli_abort(
      c(
        "No open {noun} is titled {.val {title}}.",
        "i" = "Give the number instead, or see the titles with {.code git.mr()}."
      ),
      call = call
    )
  }
  if (length(hit) > 1) {
    cli::cli_abort(
      c(
        "{length(hit)} open {noun}s share the title {.val {title}}.",
        "i" = "Use the number instead: {open$id[hit]}."
      ),
      call = call
    )
  }
  open[hit, ]
}

# Turn what the caller gave (a number or a title) into the request's number, and
# the request's row when it is known. `need_row` also looks a numeric id up, for
# commands that want its title and draft state.
mr_target <- function(ctx, id, need_row = FALSE, call = rlang::caller_env()) {
  if (
    !missing(id) &&
      is.character(id) &&
      length(id) == 1 &&
      !is.na(id) &&
      nzchar(trimws(id))
  ) {
    row <- mr_by_title(ctx, id, call)
    return(list(id = row$id, row = row))
  }
  mr_check_id(id, call)
  row <- NULL
  if (need_row) {
    open <- mr_list(ctx, "opened", n = 100)
    hit <- open[open$id == id, ]
    if (nrow(hit)) {
      row <- hit
    }
  }
  list(id = id, row = row)
}

#' @rdname git.mr
#' @export
git.pr <- git.mr

#' @rdname git.mr
#' @export
git.pr_new <- git.mr_new

#' @rdname git.mr
#' @export
git.pr_merge <- git.mr_merge

#' @rdname git.mr
#' @export
git.pr_close <- git.mr_close

#' @rdname git.mr
#' @export
git.pr_ready <- git.mr_ready

#' @rdname git.mr
#' @export
git.pr_draft <- git.mr_draft

#' @rdname git.mr
#' @export
git.pr_comment <- git.mr_comment

#' @rdname git.mr
#' @export
git.pr_show <- git.mr_show

# The branch of a GitHub pull request that easygit may delete after merging:
# only one in the same repository as the target. Returns `ref = NULL` and the
# reason otherwise.
github_deletable_head <- function(pr) {
  ref <- pick(pr, "head", "ref", .default = NULL)
  head_repo <- pick(pr, "head", "repo", "full_name", .default = NULL)
  base_repo <- pick(pr, "base", "repo", "full_name", .default = NULL)
  if (is.null(ref)) {
    return(list(
      ref = NULL,
      why = "GitHub did not say which branch it came from."
    ))
  }
  if (is.null(head_repo)) {
    return(list(
      ref = NULL,
      why = "the repository it came from no longer exists."
    ))
  }
  if (
    is.null(base_repo) || !identical(tolower(head_repo), tolower(base_repo))
  ) {
    return(list(
      ref = NULL,
      why = paste0(
        "it is in the fork ",
        head_repo,
        ", which is not yours to tidy up. Its author can delete it."
      )
    ))
  }
  list(ref = ref, why = NULL)
}

# Delete a branch on GitHub after a merge. The merge has already happened, so a
# failure here is a warning, never an error that would make the merge look
# like it failed.
github_delete_head <- function(ctx, ref) {
  encoded <- paste(
    vapply(
      strsplit(ref, "/", fixed = TRUE)[[1]],
      utils::URLencode,
      character(1),
      reserved = TRUE
    ),
    collapse = "/"
  )
  tryCatch(
    {
      api_call(
        ctx,
        paste0("/repos/", ctx$project_id, "/git/refs/heads/", encoded),
        method = "DELETE"
      )
      cli::cli_alert_success(
        "Deleted its branch {.field {ref}} from the server."
      )
      invisible(TRUE)
    },
    error = function(e) {
      cli::cli_alert_warning(
        "The merge worked, but GitHub would not delete the branch {.field {ref}}: {conditionMessage(e)}"
      )
      cli::cli_alert_info(
        "It may be protected. Delete it later with {.code git.branch_delete_remote(\"{ref}\")}."
      )
      invisible(FALSE)
    }
  )
}
