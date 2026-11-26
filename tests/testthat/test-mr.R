gl_mr <- function(
  iid,
  title,
  state = "opened",
  source = "feature",
  draft = FALSE
) {
  list(
    iid = iid,
    title = title,
    state = state,
    source_branch = source,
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

test_that("git.mr() lists GitLab merge requests", {
  repo <- local_provider_repo()
  seen <- mock_api(list(
    "GET /merge_requests" = json(list(
      gl_mr(12, "Add trend figure"),
      gl_mr(11, "WIP cleanup", draft = TRUE)
    ))
  ))
  m <- git.mr()
  expect_equal(m$id, c(12, 11))
  expect_equal(m$author, c("ada", "ada"))
  expect_equal(m$draft, c(FALSE, TRUE))
  expect_match(seen$log[[1]]$url, "state=opened")
  out <- paste(capture.output(print(m)), collapse = "\n")
  expect_match(out, "!12")
  expect_match(out, "\\[draft\\]")
  expect_match(out, "feature -> main")
  git.mr("merged")
  expect_match(seen$log[[2]]$url, "state=merged")
  expect_error(git.mr("exploded"))
})

test_that("git.pr() lists GitHub pull requests with merged state worked out", {
  repo <- local_provider_repo("https://github.com/acme/widgets.git")
  gh_pr <- function(n, state, merged = NULL) {
    list(
      number = n,
      title = paste("PR", n),
      state = state,
      merged_at = merged,
      head = list(ref = "feat"),
      base = list(ref = "main"),
      user = list(login = "octocat"),
      draft = FALSE,
      created_at = "2026-11-20T10:00:00Z",
      html_url = paste0("https://github.com/acme/widgets/pull/", n)
    )
  }
  seen <- mock_api(list(
    "GET /pulls" = json(list(
      gh_pr(3, "open"),
      gh_pr(2, "closed", merged = "2026-11-19T10:00:00Z"),
      gh_pr(1, "closed")
    ))
  ))
  all <- git.pr("all")
  expect_equal(all$state, c("opened", "merged", "closed"))
  expect_match(seen$log[[1]]$url, "state=all")
  expect_equal(git.pr("merged")$id, 2)
  expect_equal(git.pr("closed")$id, 1)
  expect_match(paste(capture.output(print(all)), collapse = "\n"), "#3")
})

test_that("git.pr('merged') pages until it has found merged pull requests", {
  repo <- local_provider_repo("https://github.com/acme/widgets.git")
  gh_pr <- function(n, merged_at = NULL) {
    list(
      number = n,
      title = paste("PR", n),
      state = "closed",
      merged_at = merged_at,
      head = list(ref = "feat"),
      base = list(ref = "main"),
      user = list(login = "octocat"),
      draft = FALSE,
      created_at = "2026-11-20T10:00:00Z",
      html_url = paste0("https://github.com/acme/widgets/pull/", n)
    )
  }
  seen <- mock_api(list("GET /pulls" = function(req) {
    page <- regmatches(req$url, regexec("(^|[&?])page=([0-9]+)", req$url))[[1]][
      3
    ]
    if (page == "1") {
      # 100 closed but unmerged PRs: none qualify, so page 2 must be fetched
      json(unname(lapply(101:200, gh_pr)))
    } else {
      json(list(
        gh_pr(3, "2026-11-19T10:00:00Z"),
        gh_pr(2, "2026-11-18T10:00:00Z")
      ))
    }
  }))
  m <- git.pr("merged")
  expect_equal(m$id, c(3, 2))
  expect_equal(m$state, c("merged", "merged"))
  expect_length(seen$log, 2)
  expect_match(seen$log[[1]]$url, "state=closed")
  expect_match(seen$log[[1]]$url, "per_page=100")
})

test_that("git.mr_new() needs a pushed branch and asks before opening", {
  repo <- local_provider_repo()
  expect_error(git.mr_new(), "needs a title")
  quiet(git.branch_new("feature"))
  expect_error(git.mr_new("Add figure"), "not on the server yet")
})

test_that("git.mr_new() opens a GitLab merge request from the current branch", {
  repo <- local_repo(remote = TRUE)
  quiet(git.remote_add(
    "https://gitlab.example.com/team/sub/project.git",
    name = "gitlab",
    repo = repo
  ))
  withr::local_dir(repo)
  testthat::local_mocked_bindings(auth_token = function(host) {
    list(token = "t", source = "x")
  })
  quiet(git.branch_new("feature"))
  write_file(repo, "fig.R")
  quiet(git.commit_push("Add figure"))
  # The sandbox's own remote is a local folder, so name the GitLab one explicitly
  seen <- mock_api(list(
    "POST /merge_requests" = json(list(
      iid = 15,
      web_url = "https://gitlab.example.com/team/sub/project/-/merge_requests/15"
    )),
    "GET /projects/team%2Fsub%2Fproject" = json(list(default_branch = "main"))
  ))

  withr::local_options(easygit.interactive = FALSE)
  expect_error(git.mr_new("Add figure", remote = "gitlab"), "needs a human")
  expect_false(any(vapply(
    seen$log,
    function(r) r$method == "POST",
    logical(1)
  )))

  msgs <- all_messages(
    res <- git.mr_new(
      "Add figure",
      description = "Closes #3",
      draft = TRUE,
      confirm = FALSE,
      remote = "gitlab"
    )
  )
  post <- Filter(function(r) r$method == "POST", seen$log)[[1]]
  sent <- if (is.character(post$body)) {
    jsonlite::fromJSON(post$body, simplifyVector = FALSE)
  } else {
    post$body
  }
  expect_equal(sent$source_branch, "feature")
  expect_equal(sent$target_branch, "main")
  expect_equal(sent$title, "Draft: Add figure")
  expect_equal(sent$description, "Closes #3")
  expect_equal(res$id, 15)
  expect_match(msgs, "merge request 15")
})

test_that("git.mr_new() opens a GitHub pull request and refuses same-branch requests", {
  repo <- local_repo(remote = TRUE)
  quiet(git.remote_add(
    "https://github.com/acme/widgets.git",
    name = "github",
    repo = repo
  ))
  withr::local_dir(repo)
  testthat::local_mocked_bindings(auth_token = function(host) {
    list(token = "t", source = "x")
  })
  seen <- mock_api(list(
    "POST /pulls" = json(list(
      number = 9,
      html_url = "https://github.com/acme/widgets/pull/9"
    )),
    "GET /repos/acme/widgets" = json(list(default_branch = "main"))
  ))
  expect_error(
    git.mr_new("Nope", confirm = FALSE, remote = "github", target = "main"),
    "Source and target"
  )

  quiet(git.branch_new("feature"))
  write_file(repo, "x.R")
  quiet(git.commit_push("Work"))
  local_answers("y")
  res <- quiet(git.pr_new("Add x", remote = "github"))
  expect_equal(res$id, 9)
  post <- Filter(function(r) r$method == "POST", seen$log)[[1]]
  sent <- if (is.character(post$body)) {
    jsonlite::fromJSON(post$body, simplifyVector = FALSE)
  } else {
    post$body
  }
  expect_equal(c(sent$head, sent$base), c("feature", "main"))
})

test_that("git.mr_new() warns about unpushed commits", {
  repo <- local_repo(remote = TRUE)
  quiet(git.remote_add(
    "https://gitlab.example.com/team/sub/project.git",
    name = "gitlab",
    repo = repo
  ))
  withr::local_dir(repo)
  testthat::local_mocked_bindings(auth_token = function(host) {
    list(token = "t", source = "x")
  })
  quiet(git.branch_new("feature"))
  write_file(repo, "a.R")
  quiet(git.commit_push("First"))
  write_file(repo, "b.R")
  quiet(git.commit("Second, not pushed"))
  mock_api(list(
    "POST /merge_requests" = json(list(iid = 1, web_url = "u")),
    "GET /projects/team%2Fsub%2Fproject" = json(list(default_branch = "main"))
  ))
  expect_warning(
    quiet(git.mr_new("Add", confirm = FALSE, remote = "gitlab")),
    "not pushed"
  )
})

test_that("merging and closing ask first and call the right endpoints", {
  repo <- local_provider_repo()
  seen <- mock_api(list(
    "PUT /merge_requests/12/merge" = json(list(state = "merged")),
    "PUT /merge_requests/12" = json(list(state = "closed"))
  ))
  withr::local_options(easygit.interactive = FALSE)
  expect_error(git.mr_merge(12), "needs a human")
  expect_error(git.mr_close(12), "needs a human")
  expect_length(seen$log, 0)
  expect_error(git.mr_merge(), "request number")
  expect_error(git.mr_merge("twelve", confirm = FALSE), "request number")

  quiet(git.mr_merge(12, squash = TRUE, delete_branch = TRUE, confirm = FALSE))
  sent <- seen$log[[1]]$body
  sent <- if (is.character(sent)) {
    jsonlite::fromJSON(sent, simplifyVector = FALSE)
  } else {
    sent
  }
  expect_true(sent$squash)
  expect_true(sent$should_remove_source_branch)

  local_answers("y")
  quiet(git.mr_close(12))
  expect_match(seen$log[[2]]$url, "/merge_requests/12$")
  local_answers("n")
  expect_error(quiet(git.mr_close(12)), "Canceled")
})

test_that("GitHub merges use merge methods and can delete the branch", {
  repo <- local_provider_repo("https://github.com/acme/widgets.git")
  seen <- mock_api(list(
    "PUT /pulls/9/merge" = json(list(merged = TRUE)),
    "PATCH /pulls/9" = json(list(state = "closed")),
    "DELETE /git/refs/heads/feat" = httr2::response(status_code = 204),
    "GET /pulls/9" = json(list(head = list(ref = "feat")))
  ))
  quiet(git.pr_merge(9, squash = TRUE, delete_branch = TRUE, confirm = FALSE))
  merge <- Filter(function(r) r$method == "PUT", seen$log)[[1]]
  sent <- if (is.character(merge$body)) {
    jsonlite::fromJSON(merge$body, simplifyVector = FALSE)
  } else {
    merge$body
  }
  expect_equal(sent$merge_method, "squash")
  expect_true(any(vapply(
    seen$log,
    function(r) r$method == "DELETE",
    logical(1)
  )))
  quiet(git.pr_close(9, confirm = FALSE))
  expect_true(any(vapply(
    seen$log,
    function(r) r$method == "PATCH",
    logical(1)
  )))
})
