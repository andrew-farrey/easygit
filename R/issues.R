#' Issues on GitHub and GitLab
#'
#' An *issue* is a tracked task, bug or question attached to a project. These
#' commands use one vocabulary for GitHub and GitLab.
#'
#' * `git.issue()` lists them, with how many comments each has.
#' * `git.issue_show()` reads one: its description and every comment, in order.
#' * `git.issue_new()` opens one.
#' * `git.issue_comment()` adds a comment to one.
#' * `git.issue_close()` closes one, and `git.issue_reopen()` opens it again.
#' * `git.issue_edit()` changes its title, description, labels or assignee.
#'
#' Opening, commenting, editing, closing and reopening notify other people, so
#' each asks for confirmation. In scripts they refuse unless you pass
#' `confirm = FALSE`. Listing and reading change nothing.
#'
#' GitHub counts pull requests as a kind of issue; `git.issue()` leaves them
#' out, since `git.mr()` / `git.pr()` lists them.
#'
#' @param state Which to list: `"opened"` (default), `"closed"` or `"all"`.
#' @param n How many to list.
#' @param title Title of the new issue.
#' @param description Longer text. Markdown is fine.
#' @param labels Character vector of labels to attach. GitHub and GitLab both
#'   create labels that do not exist yet. For `git.issue_edit()` this is the
#'   complete new set.
#' @param id The issue number: GitLab's `#12` and GitHub's `#12` are both `12`.
#' @param body The comment's text. Markdown is fine.
#' @param add_labels,remove_labels Labels to add or take off, leaving the rest
#'   as they are.
#' @param assignee For `git.issue_edit()`, the username (not the display name)
#'   to assign the issue to. `""` removes the assignee.
#' @param system For `git.issue_show()` on GitLab: also include the server's
#'   automatic notes ("closed", "changed the description", "added the label").
#'   The default shows only what people wrote.
#' @param confirm Set to `FALSE` to skip the confirmation question (scripts).
#' @param repo Path to the repository.
#' @param remote Remote name, or a project address such as
#'   `"https://git.mycompany.com/team/project"`.
#'
#' @return `git.issue()` returns a tibble with `id`, `title`, `state`,
#'   `author`, `assignee`, `labels`, `comments` (how many), `created`, `url`, and
#'   the provider's full record in `raw`. `git.issue_show()` returns the
#'   conversation as a tibble with one row per entry: the opening description
#'   first (`kind` is `"description"`), then each comment (`"comment"`), with
#'   `author`, `created` and `body`. The issue's own details are in its `issue`
#'   attribute. The others invisibly return the affected issue as a one-row
#'   tibble.
#' @family CI/CD
#' @export
#' @examples
#' \dontrun{
#' git.issue()                 # the list, with comment counts
#' git.issue_show(7)           # read issue 7: description and every comment
#' git.issue_new("Plot axis is mislabelled", labels = "bug")
#' git.issue_comment(7, "Fixed in the latest push.")
#' git.issue_close(7)
#' git.issue_reopen(7)         # it came back
#'
#' # Change an existing issue
#' git.issue_edit(7, add_labels = "urgent", assignee = "grace")
#' git.issue_edit(7, title = "Plot axis labels overlap", remove_labels = "plots")
#'
#' # The conversation is a tibble, so it can be filtered like any other
#' thread <- git.issue_show(7)
#' thread[thread$author == "ada", ]
#' }
git.issue <- function(
  state = c("opened", "closed", "all"),
  n = 20,
  repo = ".",
  remote = NULL
) {
  state <- rlang::arg_match(state)
  ctx <- provider_context(repo, remote)
  if (ctx$provider == "gitlab") {
    items <- api_list(
      ctx,
      paste0("/projects/", ctx$project_id, "/issues"),
      query = list(state = state, order_by = "created_at", sort = "desc"),
      n = n
    )
    out <- tibble::tibble(
      id = pick_num(items, "iid"),
      title = pick_chr(items, "title"),
      state = pick_chr(items, "state"),
      author = pick_chr(items, "author", "username"),
      assignee = pick_chr(items, "assignee", "username"),
      labels = lapply(items, function(i) as.character(unlist(i$labels))),
      comments = as.integer(pick_num(items, "user_notes_count")),
      created = as_time(pick_chr(items, "created_at")),
      url = pick_chr(items, "web_url")
    )
  } else {
    items <- gh_issue_items(ctx, state, n)
    out <- tibble::tibble(
      id = pick_num(items, "number"),
      title = pick_chr(items, "title"),
      state = ifelse(pick_chr(items, "state") == "open", "opened", "closed"),
      author = pick_chr(items, "user", "login"),
      assignee = pick_chr(items, "assignee", "login"),
      labels = lapply(items, function(i) {
        vapply(
          i$labels,
          function(l) as.character(pick(l, "name")),
          character(1)
        )
      }),
      comments = as.integer(pick_num(items, "comments")),
      created = as_time(pick_chr(items, "created_at")),
      url = pick_chr(items, "html_url")
    )
  }
  out$provider <- rep(ctx$provider, nrow(out))
  out$raw <- items
  structure(out, class = c("easygit_issue", class(out)))
}

#' @rdname git.issue
#' @export
git.issue_show <- function(
  id,
  system = FALSE,
  repo = ".",
  remote = NULL
) {
  if (missing(id)) {
    id <- NULL
  }
  issue_check_id(id)
  ctx <- provider_context(repo, remote)
  gitlab <- ctx$provider == "gitlab"
  base <- paste0(
    if (gitlab) "/projects/" else "/repos/",
    ctx$project_id,
    "/issues/",
    id
  )
  issue <- api_call(ctx, base)
  notes <- api_list(
    ctx,
    paste0(base, if (gitlab) "/notes" else "/comments"),
    query = if (gitlab) list(sort = "asc", order_by = "created_at"),
    n = 500L
  )
  if (gitlab) {
    is_system <- vapply(
      notes,
      function(x) isTRUE(pick(x, "system", .default = FALSE)),
      logical(1)
    )
    notes <- notes[!is_system | system]
    is_system <- is_system[!is_system | system]
  } else {
    is_system <- rep(FALSE, length(notes))
  }
  author_key <- if (gitlab) c("author", "username") else c("user", "login")
  head <- tibble::tibble(
    kind = "description",
    author = pick(
      issue,
      author_key[1],
      author_key[2],
      .default = NA_character_
    ),
    created = as_time(pick(
      issue,
      "created_at",
      .default = NA_character_
    )),
    body = pick(
      issue,
      if (gitlab) "description" else "body",
      .default = NA_character_
    )
  )
  thread <- tibble::tibble(
    kind = if (length(notes)) {
      ifelse(is_system, "system", "comment")
    } else {
      character()
    },
    author = pick_chr(notes, author_key[1], author_key[2]),
    created = as_time(pick_chr(notes, "created_at")),
    body = pick_chr(notes, "body")
  )
  out <- rbind(head, thread)
  out$body[is.na(out$body)] <- ""
  labels <- if (gitlab) {
    as.character(unlist(issue$labels))
  } else {
    vapply(
      issue$labels %||% list(),
      function(l) as.character(pick(l, "name")),
      character(1)
    )
  }
  structure(
    out,
    class = c("easygit_thread", class(out)),
    issue = list(
      id = id,
      sigil = "#",
      hint = paste0("git.issue_comment(", id, ", \"...\")"),
      title = pick(issue, "title", .default = NA_character_),
      state = if (
        identical(
          as.character(pick(issue, "state", .default = "")),
          "closed"
        )
      ) {
        "closed"
      } else {
        "opened"
      },
      author = head$author,
      labels = labels,
      url = pick(
        issue,
        if (gitlab) "web_url" else "html_url",
        .default = NA_character_
      ),
      provider = ctx$provider
    )
  )
}

# GitHub lists pull requests among issues. Page until `n` real issues are found.
gh_issue_items <- function(ctx, state, n, call = rlang::caller_env()) {
  gh_state <- switch(state, opened = "open", closed = "closed", all = "all")
  items <- list()
  page <- 1L
  while (length(items) < n && page <= 10L) {
    batch <- api_call(
      ctx,
      paste0("/repos/", ctx$project_id, "/issues"),
      query = list(
        state = gh_state,
        sort = "created",
        direction = "desc",
        per_page = 100L,
        page = page
      ),
      call = call
    )
    items <- c(items, Filter(function(i) is.null(i$pull_request), batch))
    if (length(batch) < 100L) {
      break
    }
    page <- page + 1L
  }
  utils::head(items, n)
}

#' @export
print.easygit_issue <- function(x, ...) {
  if (nrow(x) == 0) {
    cli::cat_line("No issues.")
    return(invisible(x))
  }
  for (i in seq_len(nrow(x))) {
    state_col <- if (x$state[i] == "opened") cli::col_green else cli::col_silver
    labels <- x$labels[[i]]
    cli::cat_line(
      format(paste0("#", format(x$id[i], scientific = FALSE)), width = 6),
      " ",
      state_col(format(x$state[i], width = 7)),
      " ",
      x$title[i],
      cli::col_silver(paste0(
        "  (",
        x$author[i],
        if (length(labels)) paste0("; ", paste(labels, collapse = ", ")),
        if (!is.na(x$comments[i]) && x$comments[i] > 0) {
          paste0("; ", x$comments[i], " comment", if (x$comments[i] != 1) "s")
        },
        ")"
      ))
    )
  }
  invisible(x)
}

#' @rdname git.issue
#' @export
git.issue_new <- function(
  title,
  description = "",
  labels = NULL,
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
      "An issue needs a title.",
      "i" = "Try {.code git.issue_new(\"Plot axis is mislabelled\")}."
    ))
  }
  ctx <- provider_context(repo, remote)
  confirm_action(
    what = paste0(
      "open an issue on ",
      ctx$path,
      " (people watching it are notified)"
    ),
    details = title,
    confirm = confirm
  )
  if (ctx$provider == "gitlab") {
    body <- list(title = title, description = description)
    if (length(labels)) {
      body$labels <- paste(labels, collapse = ",")
    }
    rec <- api_call(
      ctx,
      paste0("/projects/", ctx$project_id, "/issues"),
      method = "POST",
      body = body
    )
    id <- pick(rec, "iid")
    url <- pick(rec, "web_url", .default = NA_character_)
  } else {
    body <- list(title = title, body = description)
    if (length(labels)) {
      body$labels <- as.list(labels)
    }
    rec <- api_call(
      ctx,
      paste0("/repos/", ctx$project_id, "/issues"),
      method = "POST",
      body = body
    )
    id <- pick(rec, "number")
    url <- pick(rec, "html_url", .default = NA_character_)
  }
  cli::cli_alert_success("Opened issue {id}: {.url {url}}")
  invisible(issue_row(ctx, id, title, url, rec))
}

#' @rdname git.issue
#' @export
git.issue_comment <- function(
  id,
  body,
  confirm = TRUE,
  repo = ".",
  remote = NULL
) {
  issue_check_id(id)
  if (
    missing(body) ||
      !is.character(body) ||
      length(body) != 1 ||
      !nzchar(trimws(body))
  ) {
    cli::cli_abort(c(
      "A comment needs some text.",
      "i" = "Try {.code git.issue_comment(7, \"Fixed in the latest push.\")}."
    ))
  }
  ctx <- provider_context(repo, remote)
  confirm_action(
    what = paste0(
      "post a comment on issue ",
      id,
      " of ",
      ctx$path,
      " (others are notified)"
    ),
    details = body,
    confirm = confirm
  )
  if (ctx$provider == "gitlab") {
    rec <- api_call(
      ctx,
      paste0("/projects/", ctx$project_id, "/issues/", id, "/notes"),
      method = "POST",
      body = list(body = body)
    )
  } else {
    rec <- api_call(
      ctx,
      paste0("/repos/", ctx$project_id, "/issues/", id, "/comments"),
      method = "POST",
      body = list(body = body)
    )
  }
  cli::cli_alert_success("Commented on issue {id}.")
  invisible(issue_row(ctx, id, NA_character_, NA_character_, rec))
}

#' @rdname git.issue
#' @export
git.issue_close <- function(id, confirm = TRUE, repo = ".", remote = NULL) {
  issue_check_id(id)
  ctx <- provider_context(repo, remote)
  confirm_action(
    what = paste0("close issue ", id, " of ", ctx$path),
    confirm = confirm
  )
  if (ctx$provider == "gitlab") {
    rec <- api_call(
      ctx,
      paste0("/projects/", ctx$project_id, "/issues/", id),
      method = "PUT",
      body = list(state_event = "close")
    )
  } else {
    rec <- api_call(
      ctx,
      paste0("/repos/", ctx$project_id, "/issues/", id),
      method = "PATCH",
      body = list(state = "closed")
    )
  }
  cli::cli_alert_success("Closed issue {id}.")
  invisible(issue_row(
    ctx,
    id,
    pick(rec, "title", .default = NA_character_),
    NA_character_,
    rec
  ))
}

#' @rdname git.issue
#' @export
git.issue_reopen <- function(id, confirm = TRUE, repo = ".", remote = NULL) {
  issue_check_id(id)
  ctx <- provider_context(repo, remote)
  confirm_action(
    what = paste0("reopen issue ", id, " of ", ctx$path),
    confirm = confirm
  )
  rec <- if (ctx$provider == "gitlab") {
    api_call(
      ctx,
      paste0("/projects/", ctx$project_id, "/issues/", id),
      method = "PUT",
      body = list(state_event = "reopen")
    )
  } else {
    api_call(
      ctx,
      paste0("/repos/", ctx$project_id, "/issues/", id),
      method = "PATCH",
      body = list(state = "open")
    )
  }
  cli::cli_alert_success("Reopened issue {id}.")
  invisible(issue_row(
    ctx,
    id,
    pick(rec, "title", .default = NA_character_),
    NA_character_,
    rec
  ))
}

#' @rdname git.issue
#' @export
git.issue_edit <- function(
  id,
  title = NULL,
  description = NULL,
  labels = NULL,
  add_labels = NULL,
  remove_labels = NULL,
  assignee = NULL,
  confirm = TRUE,
  repo = ".",
  remote = NULL
) {
  issue_check_id(id)
  for (arg in list(title, description, assignee)) {
    if (!is.null(arg) && (!is.character(arg) || length(arg) != 1)) {
      cli::cli_abort(
        "{.arg title}, {.arg description} and {.arg assignee} are each one piece of text."
      )
    }
  }
  if (!is.null(title) && !nzchar(trimws(title))) {
    cli::cli_abort("An issue cannot have an empty title.")
  }
  if (!is.null(labels) && (!is.null(add_labels) || !is.null(remove_labels))) {
    cli::cli_abort(c(
      "Use {.arg labels} (the whole set) or {.arg add_labels} / {.arg remove_labels}, not both.",
      "i" = "{.code git.issue_edit(7, add_labels = \"bug\")} adds one and leaves the rest."
    ))
  }
  changes <- c(
    if (!is.null(title)) "the title",
    if (!is.null(description)) "the description",
    if (!is.null(labels)) "the labels",
    if (length(add_labels) || length(remove_labels)) "the labels",
    if (!is.null(assignee)) "the assignee"
  )
  if (length(changes) == 0) {
    cli::cli_abort(c(
      "Nothing to change.",
      "i" = "Give at least one of {.arg title}, {.arg description}, {.arg labels}, {.arg add_labels}, {.arg remove_labels} or {.arg assignee}.",
      "i" = "To leave an issue unassigned, use {.code assignee = \"\"}."
    ))
  }
  ctx <- provider_context(repo, remote)
  confirm_action(
    what = paste0(
      "change ",
      paste(unique(changes), collapse = " and "),
      " of issue ",
      id,
      " in ",
      ctx$path,
      " (people watching it are notified)"
    ),
    details = c(
      if (!is.null(title)) paste0("title: ", title),
      if (!is.null(labels)) paste0("labels: ", paste(labels, collapse = ", ")),
      if (length(add_labels)) {
        paste0("add labels: ", paste(add_labels, collapse = ", "))
      },
      if (length(remove_labels)) {
        paste0("remove labels: ", paste(remove_labels, collapse = ", "))
      },
      if (!is.null(assignee)) {
        if (nzchar(assignee)) paste0("assign to: ", assignee) else "unassign"
      }
    ),
    confirm = confirm
  )
  if (ctx$provider == "gitlab") {
    path <- paste0("/projects/", ctx$project_id, "/issues/", id)
    body <- list()
    body$title <- title
    body$description <- description
    if (!is.null(labels)) {
      body$labels <- paste(labels, collapse = ",")
    }
    if (length(add_labels)) {
      body$add_labels <- paste(add_labels, collapse = ",")
    }
    if (length(remove_labels)) {
      body$remove_labels <- paste(remove_labels, collapse = ",")
    }
    if (!is.null(assignee)) {
      body$assignee_ids <- if (nzchar(assignee)) {
        list(gitlab_user_id(ctx, assignee))
      } else {
        list()
      }
    }
    rec <- api_call(ctx, path, method = "PUT", body = body)
  } else {
    path <- paste0("/repos/", ctx$project_id, "/issues/", id)
    body <- list()
    body$title <- title
    body$body <- description
    if (!is.null(labels)) {
      body$labels <- as.list(labels)
    }
    if (length(add_labels) || length(remove_labels)) {
      current <- api_call(ctx, path)
      have <- vapply(
        current$labels %||% list(),
        \(l) as.character(pick(l, "name")),
        character(1)
      )
      body$labels <- as.list(setdiff(union(have, add_labels), remove_labels))
    }
    if (!is.null(assignee)) {
      body$assignees <- if (nzchar(assignee)) list(assignee) else list()
    }
    rec <- api_call(ctx, path, method = "PATCH", body = body)
  }
  cli::cli_alert_success(
    "Updated {paste(unique(changes), collapse = ' and ')} of issue {id}."
  )
  invisible(issue_row(
    ctx,
    id,
    pick(rec, "title", .default = NA_character_),
    pick(
      rec,
      "web_url",
      .default = pick(rec, "html_url", .default = NA_character_)
    ),
    rec
  ))
}

# GitLab assigns by numeric user id, so turn a username into one.
gitlab_user_id <- function(ctx, username, call = rlang::caller_env()) {
  users <- api_call(
    ctx,
    "/users",
    query = list(username = username),
    call = call
  )
  if (length(users) == 0) {
    cli::cli_abort(
      c(
        "{ctx$host} has no user named {.val {username}}.",
        "i" = "Use the username (the part after the @ on their profile), not their display name."
      ),
      call = call
    )
  }
  users[[1]]$id
}

issue_row <- function(ctx, id, title, url, rec) {
  tibble::tibble(
    id = id,
    title = title,
    url = url,
    provider = ctx$provider,
    raw = list(rec)
  )
}

issue_check_id <- function(id, call = rlang::caller_env()) {
  if (!is.numeric(id) || length(id) != 1 || is.na(id) || id < 1) {
    cli::cli_abort(
      c(
        "Give the issue number, e.g. {.code git.issue_close(7)}.",
        "i" = "List them with {.code git.issue()}."
      ),
      call = call
    )
  }
}
