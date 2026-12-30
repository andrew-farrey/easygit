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
    sha = paste0("sha", iid),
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

  msgs <- all_messages({
    res <- git.mr_new(
      "Add figure",
      description = "Closes #3",
      draft = TRUE,
      confirm = FALSE,
      remote = "gitlab"
    )
  })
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
    "PUT /merge_requests/12" = json(list(state = "closed")),
    "GET /merge_requests" = json(list(gl_mr(12, "Add figure")))
  ))
  puts <- function() Filter(function(r) r$method == "PUT", seen$log)
  withr::local_options(easygit.interactive = FALSE)
  expect_error(git.mr_merge(12), "needs a human")
  expect_error(git.mr_close(12), "needs a human")
  expect_length(puts(), 0)
  expect_error(git.mr_merge(), "request number")
  expect_error(git.mr_merge(0, confirm = FALSE), "request number")

  quiet(git.mr_merge(12, squash = TRUE, delete_branch = TRUE, confirm = FALSE))
  sent <- puts()[[1]]$body
  sent <- if (is.character(sent)) {
    jsonlite::fromJSON(sent, simplifyVector = FALSE)
  } else {
    sent
  }
  expect_true(sent$squash)
  expect_true(sent$should_remove_source_branch)
  # The commit being merged is named, as servers with "require SHA" demand
  expect_equal(sent$sha, "sha12")

  local_answers("y")
  quiet(git.mr_close(12))
  expect_match(puts()[[2]]$url, "/merge_requests/12$")
  local_answers("n")
  expect_error(quiet(git.mr_close(12)), "Canceled")
})

test_that("a request outside the open list still has its commit named when merged", {
  repo <- local_provider_repo()
  seen <- mock_api(list(
    "PUT /merge_requests/99/merge" = json(list(state = "merged")),
    "GET /merge_requests/99" = json(list(
      iid = 99,
      title = "Old",
      sha = "abc99"
    )),
    "GET /merge_requests" = json(list())
  ))
  quiet(git.mr_merge(99, confirm = FALSE))
  put <- Filter(function(r) r$method == "PUT", seen$log)[[1]]
  sent <- if (is.character(put$body)) {
    jsonlite::fromJSON(put$body, simplifyVector = FALSE)
  } else {
    put$body
  }
  expect_equal(sent$sha, "abc99")
})

test_that("a request can be merged or closed by its exact title", {
  repo <- local_provider_repo()
  seen <- mock_api(list(
    "PUT /merge_requests/12/merge" = json(list(state = "merged")),
    "PUT /merge_requests/12" = json(list(state = "closed")),
    "GET /merge_requests" = json(list(
      gl_mr(12, "Add figure"),
      gl_mr(13, "Fix typo"),
      gl_mr(14, "Same title"),
      gl_mr(15, "same TITLE")
    ))
  ))
  puts <- function() Filter(function(r) r$method == "PUT", seen$log)

  # Case and surrounding space do not matter, and it merges the right one
  quiet(git.mr_merge("  add FIGURE ", confirm = FALSE))
  expect_match(puts()[[1]]$url, "/merge_requests/12/merge$")
  quiet(git.mr_close("Add figure", confirm = FALSE))
  expect_match(puts()[[2]]$url, "/merge_requests/12$")

  # The confirmation names the request, so a title match is visible before it acts
  local_answers("n")
  out <- paste(
    capture.output(try(quiet(git.mr_merge("Add figure")), silent = TRUE)),
    collapse = "\n"
  )
  expect_match(out, "Add figure")

  # No match, and two matches: stop and say so, never guess
  n_puts <- length(puts())
  expect_error(
    git.mr_merge("Nothing like it", confirm = FALSE),
    "No open merge request is titled"
  )
  expect_error(
    git.mr_merge("Same title", confirm = FALSE),
    "2 open merge requests share"
  )
  expect_length(puts(), n_puts)
})

test_that("draft markers are recognized in the forms GitLab uses", {
  expect_equal(mr_strip_draft("Draft: Add figure"), "Add figure")
  expect_equal(mr_strip_draft("[Draft] Add figure"), "Add figure")
  expect_equal(mr_strip_draft("(draft) Add figure"), "Add figure")
  expect_equal(mr_strip_draft("WIP: Add figure"), "Add figure")
  expect_equal(mr_strip_draft("Draft - Add figure"), "Add figure")
  expect_equal(mr_strip_draft("Add figure"), "Add figure")
  # A word that merely starts with "draft" is not a marker
  expect_equal(mr_strip_draft("Drafting a plan"), "Drafting a plan")
  expect_true(all(mr_is_draft_title(c("Draft: x", "[WIP] x"))))
  expect_false(mr_is_draft_title("Redraft: x"))
})

test_that("git.mr_ready() clears the draft marker on GitLab so it can be merged", {
  repo <- local_provider_repo()
  seen <- mock_api(list(
    "PUT /merge_requests/7" = json(list(
      iid = 7,
      title = "easygit smoke test",
      draft = FALSE
    )),
    "GET /merge_requests/7" = json(list(
      iid = 7,
      title = "Draft: easygit smoke test",
      draft = TRUE
    )),
    "GET /merge_requests" = json(list(
      gl_mr(7, "Draft: easygit smoke test", draft = TRUE)
    ))
  ))
  puts <- function() Filter(function(r) r$method == "PUT", seen$log)
  withr::local_options(easygit.interactive = FALSE)
  expect_error(git.mr_ready(7), "needs a human")
  expect_length(puts(), 0)

  # By number, and by title (the draft prefix is ignored when matching)
  msgs <- all_messages(git.mr_ready(7, confirm = FALSE))
  expect_match(msgs, "Marked merge request 7 as ready")
  expect_match(msgs, "git.mr_merge")
  sent <- puts()[[1]]$body
  sent <- if (is.character(sent)) {
    jsonlite::fromJSON(sent, simplifyVector = FALSE)
  } else {
    sent
  }
  expect_equal(sent$title, "easygit smoke test")
  quiet(git.mr_ready("easygit smoke test", confirm = FALSE))
  expect_length(puts(), 2)
})

test_that("git.mr_ready() leaves a request that is already ready alone", {
  repo <- local_provider_repo()
  seen <- mock_api(list(
    "GET /merge_requests/8" = json(list(
      iid = 8,
      title = "Add figure",
      draft = FALSE
    ))
  ))
  msgs <- all_messages(git.mr_ready(8, confirm = FALSE))
  expect_match(msgs, "already ready")
  expect_false(any(vapply(seen$log, function(r) r$method == "PUT", logical(1))))
})

test_that("git.mr_ready() is honest when GitLab still calls it a draft", {
  repo <- local_provider_repo()
  mock_api(list(
    "PUT /merge_requests/9" = json(list(iid = 9, title = "x", draft = TRUE)),
    "GET /merge_requests/9" = json(list(
      iid = 9,
      title = "Draft: x",
      draft = TRUE
    ))
  ))
  expect_error(
    quiet(git.mr_ready(9, confirm = FALSE)),
    "still treats this merge request as a draft"
  )
})

test_that("git.mr_ready() uses GitHub's GraphQL API, since REST cannot undo a draft", {
  repo <- local_provider_repo("https://github.com/acme/widgets.git")
  seen <- mock_api(list(
    "POST /graphql" = json(list(
      data = list(
        markPullRequestReadyForReview = list(
          pullRequest = list(isDraft = FALSE)
        )
      )
    )),
    "GET /pulls/9" = json(list(
      number = 9,
      title = "Add figure",
      draft = TRUE,
      node_id = "PR_kwDOABC"
    ))
  ))
  msgs <- all_messages(git.pr_ready(9, confirm = FALSE))
  expect_match(msgs, "Marked pull request 9 as ready")
  post <- Filter(function(r) r$method == "POST", seen$log)[[1]]
  expect_match(post$url, "api.github.com/graphql$")
  body <- if (is.character(post$body)) {
    jsonlite::fromJSON(post$body, simplifyVector = FALSE)
  } else {
    post$body
  }
  expect_equal(body$variables$id, "PR_kwDOABC")
  expect_match(body$query, "markPullRequestReadyForReview")

  # GraphQL reports problems with a 200 and an "errors" list
  mock_api(list(
    "POST /graphql" = json(list(errors = list(list(message = "Not allowed")))),
    "GET /pulls/9" = json(list(
      number = 9,
      title = "Add figure",
      draft = TRUE,
      node_id = "PR_kwDOABC"
    ))
  ))
  expect_error(quiet(git.pr_ready(9, confirm = FALSE)), "Not allowed")
})

test_that("a draft request is named as a draft, not left to a bare server error", {
  repo <- local_provider_repo()
  seen <- mock_api(list(
    "PUT /merge_requests/7/merge" = json(list(state = "merged")),
    "GET /merge_requests" = json(list(
      gl_mr(7, "Draft: easygit smoke test", draft = TRUE)
    ))
  ))
  puts <- function() Filter(function(r) r$method == "PUT", seen$log)
  # By title (a leading "Draft:" is ignored when matching) and by number
  expect_error(
    git.mr_merge("easygit smoke test", confirm = FALSE),
    "is a draft"
  )
  expect_error(git.mr_merge(7, confirm = FALSE), "git.mr_ready\\(7\\)")
  expect_length(puts(), 0)
})

test_that("GitHub merges use merge methods and can delete the branch", {
  repo <- local_provider_repo("https://github.com/acme/widgets.git")
  seen <- mock_api(list(
    "PUT /pulls/9/merge" = json(list(merged = TRUE)),
    "PATCH /pulls/9" = json(list(state = "closed")),
    "DELETE /git/refs/heads/feat" = httr2::response(status_code = 204),
    "GET /pulls/9" = json(list(
      head = list(
        ref = "feat",
        sha = "abc123",
        repo = list(full_name = "acme/widgets")
      ),
      base = list(ref = "main", repo = list(full_name = "acme/widgets"))
    )),
    "GET /pulls?" = json(list(list(
      number = 9,
      title = "Add figure",
      state = "open",
      draft = FALSE,
      head = list(ref = "feat"),
      base = list(ref = "main"),
      user = list(login = "ada"),
      created_at = "2026-11-20T10:00:00Z",
      html_url = "https://github.com/acme/widgets/pull/9"
    )))
  ))
  quiet(git.pr_merge(9, squash = TRUE, delete_branch = TRUE, confirm = FALSE))
  merge <- Filter(function(r) r$method == "PUT", seen$log)[[1]]
  sent <- if (is.character(merge$body)) {
    jsonlite::fromJSON(merge$body, simplifyVector = FALSE)
  } else {
    merge$body
  }
  expect_equal(sent$merge_method, "squash")
  # Pinned to the commit that was reviewed
  expect_equal(sent$sha, "abc123")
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

test_that("merging a GitHub pull request from a fork leaves the fork's branch alone", {
  repo <- local_provider_repo("https://github.com/acme/widgets.git")
  seen <- mock_api(list(
    "PUT /pulls/10/merge" = json(list(merged = TRUE)),
    "DELETE /git/refs/heads/dev" = httr2::response(status_code = 204),
    "GET /pulls/10" = json(list(
      head = list(ref = "dev", repo = list(full_name = "stranger/widgets")),
      base = list(ref = "main", repo = list(full_name = "acme/widgets"))
    )),
    "GET /pulls?" = json(list(list(
      number = 10,
      title = "Fix typo",
      state = "open",
      draft = FALSE,
      head = list(ref = "dev"),
      base = list(ref = "main"),
      user = list(login = "stranger"),
      created_at = "2026-11-20T10:00:00Z",
      html_url = "https://github.com/acme/widgets/pull/10"
    )))
  ))
  msgs <- all_messages(
    git.pr_merge(10, delete_branch = TRUE, confirm = FALSE)
  )
  expect_match(msgs, "Merged pull request 10")
  expect_match(msgs, "in the fork stranger/widgets")
  expect_false(any(vapply(
    seen$log,
    function(r) r$method == "DELETE",
    logical(1)
  )))
})

test_that("a refused branch delete after a GitHub merge does not hide the merge", {
  repo <- local_provider_repo("https://github.com/acme/widgets.git")
  mock_api(list(
    "PUT /pulls/11/merge" = json(list(merged = TRUE)),
    "DELETE /git/refs/heads/feature%2Fplot" = httr2::response(
      status_code = 422,
      headers = list(`Content-Type` = "application/json"),
      body = charToRaw('{"message":"Reference cannot be deleted"}')
    ),
    "GET /pulls/11" = json(list(
      head = list(
        ref = "feature/plot",
        repo = list(full_name = "acme/widgets")
      ),
      base = list(ref = "main", repo = list(full_name = "acme/widgets"))
    )),
    "GET /pulls?" = json(list(list(
      number = 11,
      title = "Plot",
      state = "open",
      draft = FALSE,
      head = list(ref = "feature/plot"),
      base = list(ref = "main"),
      user = list(login = "ada"),
      created_at = "2026-11-20T10:00:00Z",
      html_url = "https://github.com/acme/widgets/pull/11"
    )))
  ))
  msgs <- all_messages(
    git.pr_merge(11, delete_branch = TRUE, confirm = FALSE)
  )
  expect_match(msgs, "Merged pull request 11")
  expect_match(msgs, "The merge worked, but GitHub would not delete")
})

test_that("an empty request list says so", {
  empty <- structure(
    tibble::tibble(),
    class = c("easygit_mr", "tbl_df", "tbl", "data.frame")
  )
  expect_output(print(empty), "No requests found")
})

test_that("a new request needs a branch to merge from", {
  testthat::local_mocked_bindings(
    provider_context = function(repo, remote) {
      list(provider = "gitlab", branch = NA_character_, root = NULL)
    }
  )
  expect_error(
    git.mr_new("Title", confirm = FALSE),
    "which branch to merge from"
  )
})
