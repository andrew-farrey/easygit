gl_mr <- function(iid, title, draft = FALSE) {
  list(
    iid = iid,
    title = title,
    state = "opened",
    source_branch = "feature",
    target_branch = "main",
    author = list(username = "ada"),
    draft = draft,
    created_at = "2026-11-20T10:00:00.000Z",
    web_url = paste0(
      "https://gitlab.example.com/team/sub/project/-/merge_requests/",
      iid
    )
  )
}

gl_mr_note <- function(
  body,
  author = "grace",
  system = FALSE,
  type = NULL,
  file = NULL,
  at = "2026-11-21T09:00:00.000Z"
) {
  note <- list(
    body = body,
    author = list(username = author),
    system = system,
    created_at = at
  )
  if (!is.null(type)) {
    note$type <- type
  }
  if (!is.null(file)) {
    note$position <- list(new_path = file)
  }
  note
}

test_that("git.mr_show() reads a GitLab request: description, comments, file notes", {
  repo <- local_provider_repo()
  mr <- gl_mr(12, "Add trend figure", draft = FALSE)
  mr$description <- "Closes the plotting task."
  seen <- mock_api(list(
    "GET /merge_requests/12/notes" = json(list(
      gl_mr_note("added 2 commits", system = TRUE),
      gl_mr_note("Why a log scale?", at = "2026-11-21T09:00:00.000Z"),
      gl_mr_note(
        "Rename this",
        author = "ada",
        type = "DiffNote",
        file = "R/plot.R",
        at = "2026-11-21T10:00:00.000Z"
      )
    )),
    "GET /merge_requests/12" = json(mr)
  ))
  thread <- git.mr_show(12)
  expect_s3_class(thread, "tbl_df")
  expect_equal(thread$kind, c("description", "comment", "inline"))
  expect_equal(thread$author, c("ada", "grace", "ada"))
  expect_equal(thread$file, c(NA, NA, "R/plot.R"))
  expect_match(seen$log[[2]]$url, "sort=asc")
  info <- attr(thread, "request")
  expect_equal(info$title, "Add trend figure")
  expect_equal(info$branches, "feature -> main")

  out <- paste(capture.output(print(thread)), collapse = "\n")
  expect_match(out, "!12")
  expect_match(out, "Add trend figure")
  expect_match(out, "feature -> main")
  expect_match(out, "commented on R/plot.R")
  expect_match(out, "2 comments")
  expect_match(out, "git.mr_comment\\(12")
  expect_false(grepl("added 2 commits", out, fixed = TRUE))

  # The server's own notes appear when asked for; a title finds the request
  mock_api(list(
    "GET /merge_requests/12/notes" = json(list(
      gl_mr_note("added 2 commits", system = TRUE)
    )),
    "GET /merge_requests/12" = json(mr),
    "GET /merge_requests" = json(list(gl_mr(12, "Add trend figure")))
  ))
  all_rows <- git.mr_show("add trend figure", system = TRUE)
  expect_equal(all_rows$kind, c("description", "system"))
})

test_that("git.mr_show() marks a draft and copes with an empty discussion", {
  repo <- local_provider_repo()
  mock_api(list(
    "GET /merge_requests/3/notes" = json(list()),
    "GET /merge_requests/3" = json(gl_mr(3, "Draft: wip", draft = TRUE))
  ))
  thread <- git.mr_show(3)
  expect_equal(nrow(thread), 1)
  out <- paste(capture.output(print(thread)), collapse = "\n")
  expect_match(out, "\\[draft\\]")
  expect_match(out, "no description")
  expect_match(out, "0 comments")
})

test_that("git.pr_show() reads a GitHub pull request: comments, reviews and file notes", {
  repo <- local_provider_repo("https://github.com/acme/widgets.git")
  pr <- list(
    number = 9,
    title = "Add figure",
    state = "open",
    merged_at = NULL,
    draft = FALSE,
    body = "Please review.",
    user = list(login = "ada"),
    head = list(ref = "feat"),
    base = list(ref = "main"),
    labels = list(list(name = "plots")),
    created_at = "2026-11-20T10:00:00Z",
    html_url = "https://github.com/acme/widgets/pull/9"
  )
  mock_api(list(
    "GET /repos/acme/widgets/pulls/9/reviews" = json(list(
      list(
        user = list(login = "grace"),
        state = "CHANGES_REQUESTED",
        body = "Two things.",
        submitted_at = "2026-11-21T11:00:00Z"
      ),
      list(
        user = list(login = "bot"),
        state = "COMMENTED",
        body = "",
        submitted_at = "2026-11-21T11:01:00Z"
      )
    )),
    "GET /repos/acme/widgets/pulls/9/comments" = json(list(
      list(
        user = list(login = "grace"),
        body = "Use a function here",
        path = "R/plot.R",
        created_at = "2026-11-21T11:00:30Z"
      )
    )),
    "GET /repos/acme/widgets/issues/9/comments" = json(list(
      list(
        user = list(login = "ada"),
        body = "Thanks!",
        created_at = "2026-11-21T12:00:00Z"
      )
    )),
    "GET /repos/acme/widgets/pulls/9" = json(pr)
  ))
  thread <- git.pr_show(9)
  expect_equal(thread$kind, c("description", "review", "inline", "comment"))
  expect_equal(thread$body[2], "[changes requested] Two things.")
  expect_equal(thread$file[3], "R/plot.R")
  expect_equal(attr(thread, "request")$labels, "plots")
  out <- paste(capture.output(print(thread)), collapse = "\n")
  expect_match(out, "#9")
  expect_match(out, "reviewed")
  expect_match(out, "3 comments")
})

test_that("git.mr_comment() posts to each provider's conversation endpoint", {
  repo <- local_provider_repo()
  seen <- mock_api(list(
    "POST /merge_requests/12/notes" = json(list(id = 1), 201)
  ))
  withr::local_options(easygit.interactive = FALSE)
  expect_error(git.mr_comment(12, "Hi"), "needs a human")
  expect_error(git.mr_comment(12, ""), "some text")
  expect_length(seen$log, 0)
  quiet(git.mr_comment(12, "Rebased on main.", confirm = FALSE))
  expect_equal(seen$log[[1]]$body$body, "Rebased on main.")

  repo2 <- local_provider_repo("https://github.com/acme/widgets.git")
  seen <- mock_api(list(
    "POST /repos/acme/widgets/issues/9/comments" = json(list(id = 1), 201)
  ))
  msgs <- all_messages(git.pr_comment(9, "Done.", confirm = FALSE))
  expect_match(msgs, "Commented on pull request 9")
  expect_equal(seen$log[[1]]$method, "POST")
})

test_that("git.mr_draft() puts a ready GitLab request back into draft", {
  repo <- local_provider_repo()
  seen <- mock_api(list(
    "PUT /merge_requests/7" = json(list(
      iid = 7,
      title = "Draft: easygit smoke test",
      draft = TRUE
    )),
    "GET /merge_requests/7" = json(list(
      iid = 7,
      title = "easygit smoke test",
      draft = FALSE
    ))
  ))
  withr::local_options(easygit.interactive = FALSE)
  expect_error(git.mr_draft(7), "needs a human")
  msgs <- all_messages(git.mr_draft(7, confirm = FALSE))
  expect_match(msgs, "Turned merge request 7 back into a draft")
  put <- Filter(function(r) r$method == "PUT", seen$log)[[1]]
  sent <- if (is.character(put$body)) {
    jsonlite::fromJSON(put$body, simplifyVector = FALSE)
  } else {
    put$body
  }
  expect_equal(sent$title, "Draft: easygit smoke test")
})

test_that("git.mr_draft() leaves a request that is already a draft alone", {
  repo <- local_provider_repo()
  seen <- mock_api(list(
    "GET /merge_requests/8" = json(list(
      iid = 8,
      title = "Draft: Add figure",
      draft = TRUE
    ))
  ))
  msgs <- all_messages(git.mr_draft(8, confirm = FALSE))
  expect_match(msgs, "already a draft")
  expect_false(any(vapply(seen$log, function(r) r$method == "PUT", logical(1))))
})

test_that("git.pr_draft() uses GitHub's convertPullRequestToDraft", {
  repo <- local_provider_repo("https://github.com/acme/widgets.git")
  seen <- mock_api(list(
    "POST /graphql" = json(list(
      data = list(
        convertPullRequestToDraft = list(pullRequest = list(isDraft = TRUE))
      )
    )),
    "GET /pulls/9" = json(list(
      number = 9,
      title = "Add figure",
      draft = FALSE,
      node_id = "PR_kwDOABC"
    ))
  ))
  msgs <- all_messages(git.pr_draft(9, confirm = FALSE))
  expect_match(msgs, "Turned pull request 9 back into a draft")
  post <- Filter(function(r) r$method == "POST", seen$log)[[1]]
  body <- if (is.character(post$body)) {
    jsonlite::fromJSON(post$body, simplifyVector = FALSE)
  } else {
    post$body
  }
  expect_match(body$query, "convertPullRequestToDraft")
  expect_equal(body$variables$id, "PR_kwDOABC")
})

test_that("a merged or closed pull request is shown as such", {
  repo <- local_provider_repo("https://github.com/acme/widgets.git")
  pr <- function(state, merged_at = NULL) {
    list(
      number = 9,
      title = "Add figure",
      state = state,
      merged_at = merged_at,
      draft = FALSE,
      body = "Please review.",
      user = list(login = "ada"),
      head = list(ref = "feat"),
      base = list(ref = "main"),
      labels = list(),
      created_at = "2026-11-20T10:00:00Z",
      html_url = "https://github.com/acme/widgets/pull/9"
    )
  }
  state_of <- function(record) {
    mock_api(list(
      "GET /repos/acme/widgets/pulls/9/reviews" = json(list()),
      "GET /repos/acme/widgets/pulls/9/comments" = json(list()),
      "GET /repos/acme/widgets/issues/9/comments" = json(list()),
      "GET /repos/acme/widgets/pulls/9" = json(record)
    ))
    attr(quiet_out(quiet(git.pr_show(9))), "request")$state
  }
  expect_equal(state_of(pr("closed", "2026-11-21T10:00:00Z")), "merged")
  expect_equal(state_of(pr("closed")), "closed")
})
