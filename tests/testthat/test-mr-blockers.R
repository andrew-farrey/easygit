gl_open_mr <- function(iid, status = "mergeable", conflicts = FALSE) {
  list(
    iid = iid,
    title = "Conflict B",
    state = "opened",
    source_branch = "conflict-b",
    target_branch = "main",
    draft = FALSE,
    sha = "abc123",
    has_conflicts = conflicts,
    detailed_merge_status = status,
    author = list(username = "ada"),
    created_at = "2026-11-20T10:00:00.000Z",
    web_url = "https://gitlab.example.com/team/sub/project/-/merge_requests/7"
  )
}

puts <- function(seen) Filter(function(r) r$method == "PUT", seen$log)

test_that("a GitLab request with conflicts is explained before anyone is asked to confirm", {
  repo <- local_provider_repo()
  seen <- mock_api(list(
    "GET /merge_requests/7" = json(gl_open_mr(
      7,
      "conflict",
      conflicts = TRUE
    )),
    "GET /merge_requests" = json(list(gl_open_mr(7, "conflict", TRUE)))
  ))
  # Non-interactive and no confirm = FALSE: if it got as far as the question it
  # would complain that it "needs a human". It must refuse first.
  withr::local_options(easygit.interactive = FALSE)
  err <- expect_error(git.mr_merge("Conflict B"), "has conflicts with")
  msg <- conditionMessage(err)
  expect_match(msg, "GitLab will not merge it")
  expect_match(msg, "git.update")
  expect_match(msg, "git.mr_merge\\(7\\)")
  expect_length(puts(seen), 0)
})

test_that("each GitLab blocker gets its own plain explanation", {
  repo <- local_provider_repo()
  cases <- c(
    ci_must_pass = "git.ci.status",
    ci_still_running = "still running",
    need_rebase = "rebased",
    discussions_not_resolved = "discussion",
    not_approved = "approval",
    requested_changes = "asked for changes",
    not_open = "not open any more",
    blocked_status = "blocks it"
  )
  for (status in names(cases)) {
    mock_api(list(
      "GET /merge_requests/7" = json(gl_open_mr(7, status)),
      "GET /merge_requests" = json(list(gl_open_mr(7, status)))
    ))
    expect_error(
      git.mr_merge(7, confirm = FALSE),
      cases[[status]],
      info = status
    )
  }
})

test_that("a request the server calls mergeable, or has not checked yet, goes ahead", {
  repo <- local_provider_repo()
  for (status in c("mergeable", "checking", "unchecked")) {
    seen <- mock_api(list(
      "PUT /merge_requests/7/merge" = json(list(state = "merged")),
      "GET /merge_requests/7" = json(gl_open_mr(7, status)),
      "GET /merge_requests" = json(list(gl_open_mr(7, status)))
    ))
    quiet(git.mr_merge(7, confirm = FALSE))
    expect_length(puts(seen), 1)
    expect_equal(puts(seen)[[1]]$body$sha, "abc123")
  }
})

test_that("a bare 405 or 409 from the merge call is explained, not passed through", {
  repo <- local_provider_repo()
  mock_api(list(
    "PUT /merge_requests/7/merge" = json(
      list(message = "405 Method Not Allowed"),
      405
    ),
    "GET /merge_requests/7" = json(gl_open_mr(7, "checking")),
    "GET /merge_requests" = json(list(gl_open_mr(7, "checking")))
  ))
  # Nothing in the request explains it, so the server's own words are kept
  expect_error(git.mr_merge(7, confirm = FALSE), "HTTP 405")

  mock_api(list(
    "PUT /merge_requests/7/merge" = json(
      list(message = "SHA does not match HEAD of source branch"),
      409
    ),
    "GET /merge_requests/7" = json(gl_open_mr(7, "mergeable")),
    "GET /merge_requests" = json(list(gl_open_mr(7, "mergeable")))
  ))
  expect_error(
    git.mr_merge(7, confirm = FALSE),
    "branch changed on the server"
  )
})

test_that("a GitHub pull request with conflicts is refused with the same explanation", {
  repo <- local_provider_repo("https://github.com/acme/widgets.git")
  pr <- list(
    number = 9,
    title = "Add figure",
    state = "open",
    draft = FALSE,
    mergeable = FALSE,
    mergeable_state = "dirty",
    head = list(ref = "feat"),
    base = list(ref = "main"),
    user = list(login = "octocat"),
    created_at = "2026-11-20T10:00:00Z",
    html_url = "https://github.com/acme/widgets/pull/9"
  )
  seen <- mock_api(list(
    "GET /repos/acme/widgets/pulls/9" = json(pr),
    "GET /repos/acme/widgets/pulls" = json(list(pr))
  ))
  err <- expect_error(git.pr_merge(9, confirm = FALSE), "has conflicts with")
  expect_match(conditionMessage(err), "GitHub will not merge it")
  expect_length(puts(seen), 0)

  pr$mergeable_state <- "blocked"
  mock_api(list(
    "GET /repos/acme/widgets/pulls/9" = json(pr),
    "GET /repos/acme/widgets/pulls" = json(list(pr))
  ))
  expect_error(git.pr_merge(9, confirm = FALSE), "required review or check")
})
