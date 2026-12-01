gl_issue_rec <- function(iid, title, state = "opened") {
  list(
    iid = iid,
    title = title,
    state = state,
    web_url = paste0(
      "https://gitlab.example.com/team/sub/project/-/issues/",
      iid
    )
  )
}

body_of <- function(req) {
  if (is.character(req$body)) {
    jsonlite::fromJSON(req$body, simplifyVector = FALSE)
  } else {
    req$body
  }
}

test_that("git.issue_reopen() uses each provider's reopen call", {
  repo <- local_provider_repo()
  seen <- mock_api(list(
    "PUT /issues/7" = json(gl_issue_rec(7, "Axis", state = "opened"))
  ))
  withr::local_options(easygit.interactive = FALSE)
  expect_error(git.issue_reopen(7), "needs a human")
  res <- quiet(git.issue_reopen(7, confirm = FALSE))
  expect_equal(seen$log[[1]]$body$state_event, "reopen")
  expect_equal(res$title, "Axis")
  expect_error(git.issue_reopen("seven", confirm = FALSE), "issue number")

  repo2 <- local_provider_repo("https://github.com/me/proj.git")
  seen <- mock_api(list(
    "PATCH /repos/me/proj/issues/7" = json(list(number = 7, title = "Axis"))
  ))
  quiet(git.issue_reopen(7, confirm = FALSE))
  expect_equal(seen$log[[1]]$body$state, "open")
})

test_that("git.issue_edit() sends only what changed to GitLab, and finds the assignee's id", {
  repo <- local_provider_repo()
  seen <- mock_api(list(
    "GET /users" = json(list(list(id = 42, username = "grace"))),
    "PUT /issues/7" = json(gl_issue_rec(7, "New title"))
  ))
  put <- function() Filter(function(r) r$method == "PUT", seen$log)[[1]]
  withr::local_options(easygit.interactive = FALSE)
  expect_error(git.issue_edit(7, title = "x"), "needs a human")
  expect_error(git.issue_edit(7, confirm = FALSE), "Nothing to change")
  expect_error(
    git.issue_edit(7, labels = "a", add_labels = "b", confirm = FALSE),
    "not both"
  )
  expect_error(git.issue_edit(7, title = " ", confirm = FALSE), "empty title")
  expect_length(seen$log, 0)

  quiet(git.issue_edit(
    7,
    title = "New title",
    add_labels = c("urgent", "bug"),
    remove_labels = "plots",
    assignee = "grace",
    confirm = FALSE
  ))
  expect_match(seen$log[[1]]$url, "username=grace")
  body <- put()$body
  expect_equal(body$title, "New title")
  expect_equal(body$add_labels, "urgent,bug")
  expect_equal(body$remove_labels, "plots")
  expect_equal(unlist(body$assignee_ids), 42)
  expect_null(body$description)
  expect_null(body$labels)

  # Replacing the whole set, and clearing the assignee
  quiet(git.issue_edit(
    7,
    labels = c("a", "b"),
    assignee = "",
    confirm = FALSE
  ))
  body <- Filter(function(r) r$method == "PUT", seen$log)[[2]]$body
  expect_equal(body$labels, "a,b")
  expect_length(body$assignee_ids, 0)
})

test_that("git.issue_edit() explains an unknown GitLab username", {
  repo <- local_provider_repo()
  mock_api(list("GET /users" = json(list())))
  expect_error(
    quiet(git.issue_edit(7, assignee = "nobody", confirm = FALSE)),
    "no user named"
  )
})

test_that("git.issue_edit() works out the label set itself on GitHub", {
  repo <- local_provider_repo("https://github.com/me/proj.git")
  seen <- mock_api(list(
    "PATCH /repos/me/proj/issues/4" = json(list(
      number = 4,
      title = "Add a legend",
      html_url = "https://github.com/me/proj/issues/4"
    )),
    "GET /repos/me/proj/issues/4" = json(list(
      number = 4,
      labels = list(list(name = "bug"), list(name = "plots"))
    ))
  ))
  res <- quiet(git.issue_edit(
    4,
    description = "More detail.",
    add_labels = "urgent",
    remove_labels = "plots",
    assignee = "grace",
    confirm = FALSE
  ))
  patch <- Filter(function(r) r$method == "PATCH", seen$log)[[1]]
  body <- body_of(patch)
  expect_equal(unlist(body$labels), c("bug", "urgent"))
  expect_equal(body$body, "More detail.")
  expect_equal(unlist(body$assignees), "grace")
  expect_equal(res$url, "https://github.com/me/proj/issues/4")

  # Unassigning sends an empty list, and a full replacement needs no lookup
  seen <- mock_api(list(
    "PATCH /repos/me/proj/issues/4" = json(list(number = 4, title = "x"))
  ))
  quiet(git.issue_edit(4, labels = "only", assignee = "", confirm = FALSE))
  expect_length(seen$log, 1)
  body <- body_of(seen$log[[1]])
  expect_length(body$assignees, 0)
  expect_equal(unlist(body$labels), "only")
})
