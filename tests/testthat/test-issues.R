gl_issue <- function(iid, title, state = "opened", labels = character()) {
  list(
    iid = iid,
    title = title,
    state = state,
    author = list(username = "ada"),
    assignee = list(username = "grace"),
    labels = as.list(labels),
    created_at = "2026-11-20T10:00:00.000Z",
    web_url = paste0(
      "https://gitlab.example.com/team/sub/project/-/issues/",
      iid
    )
  )
}

gh_issue <- function(number, title, state = "open", pr = FALSE) {
  rec <- list(
    number = number,
    title = title,
    state = state,
    user = list(login = "ada"),
    labels = list(list(name = "bug")),
    created_at = "2026-11-20T10:00:00Z",
    html_url = paste0("https://github.com/me/proj/issues/", number)
  )
  if (pr) {
    rec$pull_request <- list(url = "x")
  }
  rec
}

test_that("git.issue() lists GitLab issues", {
  repo <- local_provider_repo()
  seen <- mock_api(list(
    "GET /issues" = json(list(
      gl_issue(7, "Axis is mislabelled", labels = c("bug", "plots")),
      gl_issue(5, "Add a legend", state = "closed")
    ))
  ))
  res <- git.issue("all")
  expect_equal(res$id, c(7, 5))
  expect_equal(res$state, c("opened", "closed"))
  expect_equal(res$labels[[1]], c("bug", "plots"))
  expect_equal(res$assignee[1], "grace")
  expect_match(seen$log[[1]]$url, "state=all")
  out <- paste(capture.output(print(res)), collapse = "\n")
  expect_match(out, "#7")
  expect_match(out, "bug, plots")
})

test_that("git.issue() leaves GitHub pull requests out and fills the count", {
  repo <- local_provider_repo("https://github.com/me/proj.git", "ghp_faketoken")
  seen <- mock_api(list(
    "GET /repos/me/proj/issues" = json(list(
      gh_issue(9, "A pull request", pr = TRUE),
      gh_issue(8, "Real issue"),
      gh_issue(3, "Old", state = "closed")
    ))
  ))
  res <- git.issue("all")
  expect_equal(res$id, c(8, 3))
  expect_equal(res$state, c("opened", "closed"))
  expect_equal(res$labels[[1]], "bug")
  expect_equal(nrow(git.issue("opened", n = 1)), 1L)
  expect_output(print(git.issue()), "Real issue")

  mock_api(list("GET /repos/me/proj/issues" = json(list())))
  expect_output(print(git.issue()), "No issues")
})

test_that("git.issue_new() asks first and posts the right body on each provider", {
  repo <- local_provider_repo()
  seen <- mock_api(list(
    "POST /issues" = json(gl_issue(8, "New one"), 201)
  ))
  withr::local_options(easygit.interactive = FALSE)
  expect_error(quiet(git.issue_new("New one")), "needs a human")
  expect_error(git.issue_new(), "needs a title")
  expect_length(seen$log, 0)

  local_answers("y")
  res <- quiet(git.issue_new(
    "New one",
    description = "Details",
    labels = c("bug", "plots")
  ))
  expect_equal(seen$log[[1]]$body$title, "New one")
  expect_equal(seen$log[[1]]$body$description, "Details")
  expect_equal(seen$log[[1]]$body$labels, "bug,plots")
  expect_equal(res$id, 8)

  repo2 <- local_provider_repo(
    "https://github.com/me/proj.git",
    "ghp_faketoken"
  )
  seen <- mock_api(list(
    "POST /repos/me/proj/issues" = json(gh_issue(12, "New one"), 201)
  ))
  res <- quiet(git.issue_new(
    "New one",
    description = "Details",
    labels = "bug",
    confirm = FALSE
  ))
  expect_equal(seen$log[[1]]$body$body, "Details")
  expect_equal(unlist(seen$log[[1]]$body$labels), "bug")
  expect_equal(res$id, 12)
})

test_that("git.issue_comment() and git.issue_close() use each provider's endpoints", {
  repo <- local_provider_repo()
  seen <- mock_api(list(
    "POST /issues/7/notes" = json(list(id = 1), 201),
    "PUT /issues/7" = json(gl_issue(7, "Axis", state = "closed"))
  ))
  quiet(git.issue_comment(7, "Fixed in the latest push.", confirm = FALSE))
  expect_equal(seen$log[[1]]$body$body, "Fixed in the latest push.")
  res <- quiet(git.issue_close(7, confirm = FALSE))
  expect_equal(seen$log[[2]]$body$state_event, "close")
  expect_equal(res$title, "Axis")

  expect_error(git.issue_close("seven", confirm = FALSE), "issue number")
  expect_error(git.issue_comment(7, "", confirm = FALSE), "some text")

  repo2 <- local_provider_repo(
    "https://github.com/me/proj.git",
    "ghp_faketoken"
  )
  seen <- mock_api(list(
    "POST /repos/me/proj/issues/7/comments" = json(list(id = 1), 201),
    "PATCH /repos/me/proj/issues/7" = json(gh_issue(
      7,
      "Axis",
      state = "closed"
    ))
  ))
  quiet(git.issue_comment(7, "Done.", confirm = FALSE))
  quiet(git.issue_close(7, confirm = FALSE))
  expect_equal(seen$log[[2]]$body$state, "closed")

  local_answers("n")
  expect_error(quiet(git.issue_close(7)), "Canceled")
})
