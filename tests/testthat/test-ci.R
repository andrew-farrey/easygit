gitlab_ci_routes <- function(failed_log = NULL) {
  list(
    "GET /bridges" = json(list()),
    "GET /pipelines/101/jobs" = json(list(
      gl_job(1, "lint", "check", "success"),
      gl_job(2, "unit-tests", "test", "failed", artifact = "report.zip"),
      gl_job(3, "flaky-e2e", "test", "failed", allow_failure = TRUE),
      gl_job(4, "deploy", "deploy", "skipped")
    )),
    "GET /jobs/2/trace" = text_response(
      failed_log %||%
        paste(
          "\033[0KRunning with gitlab-runner",
          "section_start:1700000000:step_script\r\033[0Kstep_script",
          "\033[32;1m$ Rscript -e 'devtools::test()'\033[0;m",
          "-- Failed --",
          "-- 1. Failure (test-commit.R:12:3): commit saves files --",
          "Expected 2 to equal 3.",
          "\033[31;1mERROR: Job failed: exit code 1\033[0;m",
          "section_end:1700000001:step_script\r",
          "[ FAIL 1 | WARN 0 | SKIP 0 | PASS 40 ]",
          "0 errors | 0 warnings",
          sep = "\n"
        )
    ),
    "GET /jobs/3/trace" = text_response("flaky thing\nError: timeout\n"),
    "GET /pipelines" = json(list(
      gl_pipeline(101, 7, "failed"),
      gl_pipeline(100, 6, "success")
    ))
  )
}

test_that("git.ci.history() lists GitLab pipelines as a normalized tibble", {
  repo <- local_provider_repo()
  seen <- mock_api(gitlab_ci_routes())
  h <- git.ci.history(n = 2)
  expect_s3_class(h, "tbl_df")
  expect_equal(h$id, c(101, 100))
  expect_equal(h$status, c("failed", "success"))
  expect_equal(h$sha, c("abcdef1", "abcdef1"))
  expect_equal(h$name[1], "Pipeline #7")
  expect_equal(h$provider, c("gitlab", "gitlab"))
  expect_s3_class(h$created, "POSIXct")
  expect_type(h$raw, "list")
  # Filtered to the current branch, newest first, signed with the token
  expect_match(seen$log[[1]]$url, "/projects/team%2Fsub%2Fproject/pipelines")
  expect_match(seen$log[[1]]$url, "ref=main")
  expect_equal(seen$log[[1]]$token, "glpat-fake-token")
  expect_output(print(h), "failed")
})

test_that("git.ci.history() can filter by status and branch", {
  repo <- local_provider_repo()
  seen <- mock_api(gitlab_ci_routes())
  git.ci.history(branch = "release", status = "failed")
  expect_match(seen$log[[1]]$url, "ref=release")
  expect_match(seen$log[[1]]$url, "status=failed")
  expect_error(git.ci.history(status = "exploded"))
})

test_that("git.ci.status() summarizes the latest pipeline and its failures", {
  repo <- local_provider_repo()
  seen <- mock_api(gitlab_ci_routes())
  st <- git.ci.status()
  expect_s3_class(st, "easygit_ci_status")
  expect_equal(st$status, "failed")
  expect_equal(nrow(attr(st, "jobs")), 4)
  out <- paste(capture.output(print(st)), collapse = "\n")
  expect_match(out, "Pipeline 101 FAILED on main")
  expect_match(out, "unit-tests")
  expect_match(out, "allowed to fail")
  expect_match(out, "git.ci.errors")
  expect_match(out, "1 success")
  # Only one pipeline was fetched to find the latest
  expect_match(seen$log[[1]]$url, "per_page=1")
})

test_that("a project with no pipelines is explained, not treated as a failure", {
  repo <- local_provider_repo()
  mock_api(list("GET /pipelines" = json(list())))
  for (fn in list(git.ci.status, git.ci.jobs, git.ci.logs, git.ci.artifacts)) {
    msgs <- all_messages({
      res <- fn()
    })
    expect_match(msgs, "No pipelines found")
    expect_match(msgs, "gitlab-ci.yml")
    expect_null(res)
  }
  msgs <- all_messages({
    res <- git.ci.errors()
  })
  expect_match(msgs, "No pipelines found")
  expect_equal(nrow(res), 0)
})

test_that("retrying or canceling with no pipeline is still an error", {
  repo <- local_provider_repo()
  mock_api(list("GET /pipelines" = json(list())))
  expect_error(git.ci.retry(confirm = FALSE), "gitlab-ci.yml")
  expect_error(git.ci.cancel(confirm = FALSE), "gitlab-ci.yml")
})

test_that("git.ci.jobs() groups jobs by stage and keeps provider detail", {
  repo <- local_provider_repo()
  mock_api(gitlab_ci_routes())
  j <- git.ci.jobs()
  expect_equal(j$name, c("lint", "unit-tests", "flaky-e2e", "deploy"))
  expect_equal(j$stage, c("check", "test", "test", "deploy"))
  expect_equal(j$status, c("success", "failed", "failed", "skipped"))
  expect_equal(j$duration[1], 90.5)
  expect_true(j$allow_failure[3])
  expect_equal(j$run_id[1], 101)
  expect_equal(j$raw[[2]]$name, "unit-tests")
  out <- paste(capture.output(print(j)), collapse = "\n")
  expect_match(out, "check")
  expect_match(out, "unit-tests")

  # An explicit run id skips the lookup
  seen <- mock_api(gitlab_ci_routes())
  git.ci.jobs(run = 101)
  expect_false(any(grepl("/pipelines\\?", vapply(seen$log, `[[`, "", "url"))))
})

test_that("git.ci.logs() reads the first real failure and cleans the noise", {
  repo <- local_provider_repo()
  mock_api(gitlab_ci_routes())
  lg <- git.ci.logs()
  expect_s3_class(lg, "easygit_ci_log")
  expect_equal(attr(lg, "job"), "unit-tests") # not the allowed-to-fail one
  text <- paste(unclass(lg), collapse = "\n")
  expect_false(grepl("\033", text, fixed = TRUE))
  expect_false(grepl("section_start", text, fixed = TRUE))
  expect_match(text, "Failure \\(test-commit.R")
  out <- paste(capture.output(print(lg, tail = 2)), collapse = "\n")
  expect_match(out, "unit-tests")

  # By name, and tail trimming
  lg <- git.ci.logs(job = "flaky-e2e", tail = 1)
  expect_match(
    paste(capture.output(print(lg)), collapse = "\n"),
    "earlier lines hidden"
  )
  expect_error(git.ci.logs(job = "nonexistent"), "No job")
})

test_that("git.ci.errors() extracts error lines, skipping benign ones", {
  repo <- local_provider_repo()
  mock_api(gitlab_ci_routes())
  e <- git.ci.errors()
  expect_s3_class(e, "tbl_df")
  expect_setequal(unique(e$job), c("unit-tests", "flaky-e2e"))
  texts <- e$text[e$job == "unit-tests"]
  expect_true(any(grepl("Failure \\(test-commit.R", texts)))
  expect_true(any(grepl("Job failed", texts)))
  expect_false(any(grepl("0 errors", texts)))
  expect_false(any(grepl("\033", texts, fixed = TRUE)))
  expect_output(print(e), "unit-tests")
  expect_output(print(e), "git.ci.logs")
})

test_that("git.ci.errors() falls back to the log tail and handles green runs", {
  repo <- local_provider_repo()
  mock_api(gitlab_ci_routes(
    failed_log = "step one\nstep two\nstep three\nthe end"
  ))
  e <- git.ci.errors()
  expect_true("the end" %in% e$text[e$job == "unit-tests"])

  mock_api(list(
    "GET /bridges" = json(list()),
    "GET /pipelines/100/jobs" = json(list(gl_job(
      1,
      "lint",
      "check",
      "success"
    ))),
    "GET /pipelines" = json(list(gl_pipeline(100, 6, "success")))
  ))
  expect_match(
    all_messages({
      e <- git.ci.errors()
    }),
    "No failed jobs"
  )
  expect_equal(nrow(e), 0)
})

test_that("git.ci.artifacts() lists and downloads, never overwriting", {
  repo <- local_provider_repo()
  routes <- c(
    list(
      "GET /jobs/2/artifacts" = httr2::response(
        status_code = 200,
        headers = list(`Content-Type` = "application/zip"),
        body = as.raw(c(0x50, 0x4b, 3, 4))
      )
    ),
    gitlab_ci_routes()
  )
  mock_api(routes)
  a <- git.ci.artifacts()
  expect_equal(a$name, "report.zip")
  expect_equal(a$job, "unit-tests")
  expect_equal(a$size, 2500000)
  expect_false(a$expired)
  expect_output(print(a), "report.zip")

  dest <- withr::local_tempdir()
  msgs <- all_messages({
    d <- git.ci.artifacts(to = dest)
  })
  expect_match(msgs, "Downloaded 1 artifact")
  expect_true(file.exists(d$file))
  expect_equal(readBin(d$file, "raw", 4), as.raw(c(0x50, 0x4b, 3, 4)))
  expect_match(basename(d$file), "unit-tests-report")

  # A second download into the same folder is refused
  expect_error(quiet(git.ci.artifacts(to = dest)), "overwrite")
})

test_that("starting, retrying and canceling pipelines asks first", {
  repo <- local_provider_repo()
  seen <- mock_api(list(
    "POST /pipeline" = json(list(
      id = 202,
      web_url = "https://gitlab.example.com/team/sub/project/-/pipelines/202"
    )),
    "POST /pipelines/101/retry" = json(list(id = 101)),
    "POST /pipelines/101/cancel" = json(list(id = 101)),
    "GET /pipelines" = json(list(gl_pipeline(101, 7, "failed")))
  ))

  # Unattended and unconfirmed: nothing is sent
  withr::local_options(easygit.interactive = FALSE)
  expect_error(git.ci.run(), "needs a human")
  expect_error(git.ci.retry(), "needs a human")
  expect_error(git.ci.cancel(), "needs a human")
  expect_false(any(vapply(
    seen$log,
    function(r) r$method == "POST",
    logical(1)
  )))

  # Said no
  local_answers("n")
  expect_error(quiet(git.ci.run()), "Canceled")

  # Confirmed
  id <- quiet(git.ci.run(confirm = FALSE, variables = c(DEPLOY = "false")))
  expect_equal(id, 202)
  post <- Filter(function(r) r$method == "POST", seen$log)[[1]]
  expect_equal(post$body$ref, "main")
  expect_match(post$url, "/pipeline$")

  expect_equal(quiet(git.ci.retry(confirm = FALSE)), "101")
  expect_equal(quiet(git.ci.cancel(confirm = FALSE)), "101")
  expect_error(git.ci.run(variables = c("unnamed"), confirm = FALSE), "named")
})

test_that("GitLab variables are sent as key/value pairs", {
  repo <- local_provider_repo()
  seen <- mock_api(list("POST /pipeline" = json(list(id = 1, web_url = "u"))))
  quiet(git.ci.run("main", variables = c(A = "1", B = "2"), confirm = FALSE))
  sent <- seen$log[[1]]$body
  sent <- if (is.character(sent)) {
    jsonlite::fromJSON(sent, simplifyVector = FALSE)
  } else {
    sent
  }
  expect_equal(vapply(sent$variables, `[[`, "", "key"), c("A", "B"))
  expect_equal(vapply(sent$variables, `[[`, "", "value"), c("1", "2"))
})

# GitHub Actions ---------------------------------------------------------------

github_ci_routes <- function() {
  list(
    "GET /actions/runs/5001/jobs" = json(list(
      jobs = list(
        list(
          id = 91,
          name = "build",
          status = "completed",
          conclusion = "success",
          started_at = "2026-11-20T10:00:00Z",
          completed_at = "2026-11-20T10:02:00Z",
          html_url = "https://github.com/acme/widgets/actions/runs/5001/job/91",
          steps = list()
        ),
        list(
          id = 92,
          name = "test",
          status = "completed",
          conclusion = "failure",
          started_at = "2026-11-20T10:00:00Z",
          completed_at = "2026-11-20T10:03:00Z",
          html_url = "https://github.com/acme/widgets/actions/runs/5001/job/92",
          steps = list(
            list(name = "Checkout", conclusion = "success"),
            list(name = "Run tests", conclusion = "failure")
          )
        )
      )
    )),
    "GET /actions/jobs/92/logs" = text_response(paste(
      "2026-11-20T10:01:00.1234567Z ##[group]Run tests",
      "2026-11-20T10:01:01.0000000Z Error: object 'x' not found",
      "2026-11-20T10:01:02.0000000Z ##[error]Process completed with exit code 1.",
      sep = "\n"
    )),
    "GET /actions/runs/5001/artifacts" = json(list(
      artifacts = list(
        list(
          id = 700,
          name = "coverage",
          size_in_bytes = 1200000,
          expired = FALSE,
          expires_at = "2999-01-01T00:00:00Z"
        )
      )
    )),
    "GET /actions/artifacts/700/zip" = httr2::response(
      status_code = 200,
      body = as.raw(1:4)
    ),
    "GET /actions/runs" = json(list(
      total_count = 2,
      workflow_runs = list(
        gh_run(5001, "failure"),
        gh_run(5000, "success")
      )
    ))
  )
}

test_that("GitHub Actions runs come back in the same shape as GitLab pipelines", {
  repo <- local_provider_repo("https://github.com/acme/widgets.git")
  seen <- mock_api(github_ci_routes())
  h <- git.ci.history()
  expect_equal(h$status, c("failed", "success"))
  expect_equal(h$user, c("octocat", "octocat"))
  expect_equal(h$name[1], "CI #42")
  expect_equal(h$provider[1], "github")
  expect_match(seen$log[[1]]$url, "/repos/acme/widgets/actions/runs")
  expect_match(seen$log[[1]]$url, "branch=main")

  git.ci.history(status = "failed")
  expect_match(seen$log[[length(seen$log)]]$url, "status=failure")
})

test_that("GitHub jobs report the step that failed", {
  repo <- local_provider_repo("https://github.com/acme/widgets.git")
  mock_api(github_ci_routes())
  j <- git.ci.jobs()
  expect_equal(j$status, c("success", "failed"))
  expect_equal(j$failed_step, c(NA, "Run tests"))
  expect_equal(j$duration, c(120, 180))
  expect_output(print(j), "failed at: Run tests")

  st <- git.ci.status()
  expect_match(
    paste(capture.output(print(st)), collapse = "\n"),
    "Run 5001 FAILED"
  )
})

test_that("GitHub logs and errors strip timestamps", {
  repo <- local_provider_repo("https://github.com/acme/widgets.git")
  mock_api(github_ci_routes())
  lg <- git.ci.logs()
  expect_false(any(grepl("^2026-", unclass(lg))))
  e <- git.ci.errors()
  expect_equal(unique(e$job), "test")
  expect_true(any(grepl("object 'x' not found", e$text)))
})

test_that("GitHub artifacts download through the zip endpoint", {
  repo <- local_provider_repo("https://github.com/acme/widgets.git")
  mock_api(github_ci_routes())
  a <- git.ci.artifacts()
  expect_equal(a$name, "coverage")
  dest <- withr::local_tempdir()
  d <- quiet(git.ci.artifacts(to = dest))
  expect_true(file.exists(file.path(dest, "coverage.zip")))
  expect_equal(readBin(d$file, "raw", 4), as.raw(1:4))
})

test_that("GitHub needs to be told which workflow to start", {
  repo <- local_provider_repo("https://github.com/acme/widgets.git")
  seen <- mock_api(list(
    "POST /actions/workflows/ci.yml/dispatches" = httr2::response(
      status_code = 204
    ),
    "POST /actions/runs/5001/rerun-failed-jobs" = httr2::response(
      status_code = 201
    ),
    "POST /actions/runs/5001/cancel" = httr2::response(status_code = 202),
    "GET /actions/runs" = json(list(
      workflow_runs = list(gh_run(5001, "failure"))
    ))
  ))
  expect_error(git.ci.run(confirm = FALSE), "which workflow")
  msgs <- all_messages({
    id <- git.ci.run(workflow = "ci.yml", confirm = FALSE)
  })
  expect_true(is.na(id))
  expect_match(msgs, "git.ci.status")
  expect_equal(quiet(git.ci.retry(confirm = FALSE)), "5001")
  expect_equal(quiet(git.ci.cancel(confirm = FALSE)), "5001")
})

test_that("a project can be inspected without cloning it", {
  repo <- local_repo() # no remote at all
  withr::local_dir(repo)
  withr::local_options(easygit.providers = c("git.example.org" = "gitlab"))
  testthat::local_mocked_bindings(auth_token = function(host) {
    list(token = "t", source = "x")
  })
  seen <- mock_api(gitlab_ci_routes())
  h <- git.ci.history(remote = "https://git.example.org/team/other.git", n = 2)
  expect_equal(nrow(h), 2)
  expect_match(
    seen$log[[1]]$url,
    "https://git.example.org/api/v4/projects/team%2Fother/pipelines"
  )
  expect_false(grepl("ref=", seen$log[[1]]$url)) # no current branch to filter on
})

# The edges ---------------------------------------------------------------------

empty_of <- function(class) {
  structure(tibble::tibble(), class = c(class, "tbl_df", "tbl", "data.frame"))
}

test_that("empty histories, job lists and artifact lists say so", {
  expect_output(print(empty_of("easygit_ci_history")), "No pipelines found")
  expect_output(print(empty_of("easygit_ci_jobs")), "No jobs")
  expect_output(
    print(empty_of("easygit_ci_artifacts")),
    "No artifacts for this run"
  )
  expect_silent(print(empty_of("easygit_ci_errors")))
})

test_that("every status filter is translated for GitHub", {
  repo <- local_provider_repo("https://github.com/acme/widgets.git")
  seen <- mock_api(github_ci_routes())
  expected <- c(
    success = "success",
    running = "in_progress",
    pending = "queued",
    canceled = "cancelled"
  )
  for (status in names(expected)) {
    git.ci.history(status = status)
    expect_match(
      seen$log[[length(seen$log)]]$url,
      paste0("status=", expected[[status]]),
      fixed = TRUE
    )
  }
})

test_that("a job with no timing prints without a duration, and artifacts show their size", {
  repo <- local_provider_repo()
  routes <- gitlab_ci_routes()
  routes[["GET /pipelines/101/jobs"]] <- json(list(
    utils::modifyList(
      gl_job(1, "lint", "check", "success"),
      list(duration = NULL)
    )
  ))
  mock_api(routes)
  out <- paste(
    utils::capture.output(print(git.ci.jobs(run = 101))),
    collapse = "\n"
  )
  expect_match(out, "lint")
  expect_false(grepl("[0-9]s$", out))
})

test_that("ci_pick_job() finds a job by number or name and explains a miss", {
  jobs <- tibble::tibble(
    id = c(1, 2, 3),
    name = c("lint", "tests", "deploy"),
    status = c("success", "failed", "success"),
    allow_failure = c(FALSE, FALSE, FALSE)
  )
  expect_equal(ci_pick_job(jobs, 3)$name, "deploy")
  expect_equal(ci_pick_job(jobs, "2")$name, "tests")
  expect_equal(ci_pick_job(jobs, "lint")$id, 1)
  expect_error(ci_pick_job(jobs, "nope"), "No job")
  expect_error(ci_pick_job(jobs[0, ], NULL), "no jobs")
})

test_that("ci_pick_job() takes the first failure, even an allowed one, else the last job", {
  allowed <- tibble::tibble(
    id = c(1, 2),
    name = c("a", "b"),
    status = c("success", "failed"),
    allow_failure = c(FALSE, TRUE)
  )
  expect_equal(ci_pick_job(allowed, NULL)$name, "b")
  green <- allowed
  green$status <- "success"
  expect_equal(ci_pick_job(green, NULL)$name, "b")
})

test_that("downloading artifacts says when there are none, and when some expired", {
  repo <- local_provider_repo()
  routes <- gitlab_ci_routes()
  routes[["GET /pipelines/101/jobs"]] <- json(list(
    gl_job(1, "lint", "check", "success")
  ))
  mock_api(routes)
  dest <- withr::local_tempdir()
  expect_match(
    all_messages(git.ci.artifacts(to = dest)),
    "No artifacts to download"
  )

  routes[["GET /pipelines/101/jobs"]] <- json(list(
    utils::modifyList(
      gl_job(2, "unit-tests", "test", "failed", artifact = "report.zip"),
      list(artifacts_expire_at = "2000-01-01T00:00:00.000Z")
    )
  ))
  mock_api(routes)
  expect_match(
    all_messages(git.ci.artifacts(to = dest)),
    "expired artifact"
  )
})

test_that("an artifact list prints sizes, expiry and where each file went", {
  x <- structure(
    tibble::tibble(
      name = c("a", "b"),
      job = c("build", NA),
      size = c(NA, 2500000),
      expired = c(FALSE, TRUE),
      file = c("a.zip", NA)
    ),
    class = c("easygit_ci_artifacts", "tbl_df", "tbl", "data.frame")
  )
  out <- paste(utils::capture.output(print(x)), collapse = "\n")
  expect_match(out, "a  (job: build)  ? MB", fixed = TRUE)
  expect_match(out, "2.50 MB")
  expect_match(out, "expired")
  expect_match(out, "-> a.zip", fixed = TRUE)
})

test_that("git.ci.run() needs a branch when the project has none checked out", {
  testthat::local_mocked_bindings(
    provider_context = function(repo, remote) {
      list(provider = "gitlab", branch = NA_character_)
    }
  )
  expect_error(git.ci.run(confirm = FALSE), "which branch to run")
})

test_that("GitHub workflow inputs are sent as text", {
  repo <- local_provider_repo("https://github.com/acme/widgets.git")
  seen <- mock_api(list(
    "POST /actions/workflows/ci.yml/dispatches" = httr2::response(
      status_code = 204
    ),
    "GET /actions/runs" = json(list(workflow_runs = list(gh_run(5001))))
  ))
  quiet(git.ci.run(
    workflow = "ci.yml",
    variables = c(level = 3),
    confirm = FALSE
  ))
  post <- Filter(\(r) r$method == "POST", seen$log)[[1]]
  expect_equal(post$body$inputs$level, "3")
})

test_that("a GitHub project with no runs points at the workflow folder", {
  repo <- local_provider_repo("https://github.com/acme/widgets.git")
  mock_api(list("GET /actions/runs" = json(list(workflow_runs = list()))))
  expect_match(all_messages(git.ci.jobs()), "workflow in")
})

# Two workflows ran on the same commit: the newest passed, an older one failed
gh_two_workflows <- function() {
  lint <- gh_run(5002, "success")
  lint$name <- "Lint"
  old <- gh_run(4000, "failure")
  old$head_sha <- "9999999zzzzzz"
  job <- function(id, name, conclusion) {
    list(id = id, name = name, status = "completed", conclusion = conclusion)
  }
  list(
    "GET /actions/runs/5002/jobs" = json(list(
      jobs = list(job(2, "style", "success"))
    )),
    "GET /actions/runs/5001/jobs" = json(list(
      jobs = list(job(1, "check", "failure"))
    )),
    "GET /check-runs/1/annotations" = json(list(list(
      path = "tests/testthat/test-a.R",
      start_line = 3,
      annotation_level = "failure",
      title = "adds numbers",
      message = "Expected 2, got 3"
    ))),
    "GET /check-runs/2/annotations" = json(list()),
    "GET /actions/runs" = json(list(
      workflow_runs = list(lint, gh_run(5001, "failure"), old)
    ))
  )
}

local_github_repo <- function(env = parent.frame()) {
  local_provider_repo("https://github.com/acme/widgets.git", env = env)
}

test_that("git.ci.status() looks at every workflow run for the latest commit", {
  local_github_repo()
  mock_api(gh_two_workflows())
  st <- git.ci.status()
  expect_equal(st$status, "failed")
  expect_equal(st$id, 5001)
  expect_setequal(attr(st, "jobs")$name, c("check", "style"))
  expect_setequal(git.ci.jobs()$run_id, c(5001, 5002))
  expect_match(paste(capture.output(print(st)), collapse = "\n"), "Lint")
})

test_that("git.ci.tests() reports GitHub failures from check annotations", {
  local_github_repo()
  mock_api(gh_two_workflows())
  t <- git.ci.tests()
  expect_equal(t$name, "adds numbers")
  expect_equal(t$suite, "check")
  expect_equal(t$file, "tests/testthat/test-a.R")
  expect_equal(t$status, "failed")
})

# A parent pipeline whose "deploy-child" trigger job ran a failing child
gl_child_routes <- function() {
  list(
    "GET /pipelines/101/bridges" = json(list(list(
      id = 9,
      name = "deploy-child",
      stage = "deploy",
      status = "failed",
      downstream_pipeline = list(id = 202, project_id = 55, status = "failed")
    ))),
    "GET /pipelines/202/bridges" = json(list()),
    "GET /projects/55/pipelines/202/jobs" = json(list(
      gl_job(20, "publish", "deploy", "failed")
    )),
    "GET /projects/55/jobs/20/trace" = text_response("Error: no disk\n"),
    "GET /pipelines/101/test_report" = json(list(
      test_suites = list(list(
        name = "unit",
        test_cases = list(list(
          name = "adds numbers",
          status = "failed",
          execution_time = 0.5,
          file = "tests/test-a.R",
          system_output = "Expected 2, got 3"
        ))
      ))
    )),
    "GET /pipelines/202/test_report" = json(list(test_suites = list())),
    "GET /pipelines/101/jobs" = json(list(
      gl_job(1, "lint", "check", "success")
    )),
    "GET /pipelines" = json(list(gl_pipeline(101, 7, "failed")))
  )
}

test_that("jobs, logs and errors include GitLab child pipelines", {
  local_provider_repo()
  mock_api(gl_child_routes())
  j <- git.ci.jobs()
  expect_equal(j$name, c("lint", "deploy-child: publish"))
  expect_equal(git.ci.errors()$text, "Error: no disk")
  expect_match(unclass(git.ci.logs())[1], "no disk")
})

test_that("git.ci.tests() reads GitLab's test report", {
  local_provider_repo()
  mock_api(gl_child_routes())
  t <- git.ci.tests()
  expect_s3_class(t, "tbl_df")
  expect_equal(t$name, "adds numbers")
  expect_equal(t$suite, "unit")
  expect_equal(t$duration, 0.5)
  expect_equal(t$message, "Expected 2, got 3")
  expect_output(print(t), "adds numbers")
})

test_that("git.ci.history() can filter by skipped and manual", {
  local_provider_repo()
  seen <- mock_api(gitlab_ci_routes())
  git.ci.history(status = "manual")
  git.ci.history(status = "skipped")
  expect_match(seen$log[[1]]$url, "status=manual")
  expect_match(seen$log[[2]]$url, "status=skipped")
})

test_that("artifact downloads get far longer than an ordinary request", {
  local_provider_repo()
  seen <- new.env()
  mock_api(c(
    list(
      "GET /jobs/2/artifacts" = function(req) {
        seen$waited <- req$options$timeout_ms
        httr2::response(status_code = 200, body = as.raw(1:4))
      }
    ),
    gitlab_ci_routes()
  ))
  quiet(git.ci.artifacts(to = withr::local_tempdir()))
  expect_gte(seen$waited, 600000)
})
