# Optional tests against a real GitHub or GitLab server.
#
# They never run on CRAN, in CI, or anywhere the variables below are unset. To
# run them, put these in your ~/.Renviron (never in a file under version
# control) and be on the network or VPN that reaches the server:
#
#   EASYGIT_LIVE_HOST=git.mycompany.com        # the server to test # nolint: commented_code_linter
#   EASYGIT_LIVE_PROJECT=group/project         # optional: a project you can read # nolint: commented_code_linter
#
# You must also be signed in to that server (git.auth(), or the matching
# GITLAB_PAT_<HOST> / GITHUB_PAT variable). Every test here only READS: nothing
# is created, changed or deleted.

live_host <- function() {
  testthat::skip_on_cran()
  host <- Sys.getenv("EASYGIT_LIVE_HOST")
  testthat::skip_if(!nzchar(host), "Set EASYGIT_LIVE_HOST to run live tests.")
  testthat::skip_if(
    is.null(auth_token(host)),
    "Not signed in to the live host."
  )
  provider <- resolve_provider(host)
  testthat::skip_if(
    identical(provider, "other"),
    "Could not reach the live host (is the VPN connected?)."
  )
  host
}

live_remote <- function(host) {
  project <- Sys.getenv("EASYGIT_LIVE_PROJECT")
  testthat::skip_if(
    !nzchar(project),
    "Set EASYGIT_LIVE_PROJECT to test a project."
  )
  paste0("https://", host, "/", project)
}

test_that("live: the server is recognized and the sign-in checks out", {
  host <- live_host()
  expect_true(resolve_provider(host) %in% c("github", "gitlab"))

  report <- git.auth_check(host)
  needed <- report[report$required, , drop = FALSE]
  expect_true(
    all(needed$ok %in% TRUE),
    info = paste(needed$check[!(needed$ok %in% TRUE)], collapse = ", ")
  )
})

test_that("live: projects can be listed", {
  host <- live_host()
  projects <- git.project_list(host = host, n = 5)
  expect_s3_class(projects, "tbl_df")
  expect_true(all(
    c("project", "visibility", "default_branch", "url") %in% names(projects)
  ))
  expect_lte(nrow(projects), 5)
})

test_that("live: a project's details, requests, issues and pipelines can be read", {
  host <- live_host()
  remote <- live_remote(host)
  tmp <- withr::local_tempdir()

  info <- git.project(repo = tmp, remote = remote)
  expect_equal(info$host, host)
  expect_true(info$role %in% c("ours", "theirs", "fork"))
  expect_false(is.na(info$default_branch))

  expect_s3_class(git.mr("all", n = 3, repo = tmp, remote = remote), "tbl_df")
  expect_s3_class(
    git.issue("all", n = 3, repo = tmp, remote = remote),
    "tbl_df"
  )
  expect_s3_class(git.ci.history(n = 3, repo = tmp, remote = remote), "tbl_df")
})
