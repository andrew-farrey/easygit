test_that("remote addresses are parsed in every common shape", {
  p <- parse_remote_url("https://gitlab.example.com/team/sub/project.git")
  expect_equal(p$host, "gitlab.example.com")
  expect_equal(p$path, "team/sub/project")
  expect_true(is.na(p$port))

  p <- parse_remote_url("git@git.corp.com:group/proj.git")
  expect_equal(c(p$host, p$path), c("git.corp.com", "group/proj"))

  p <- parse_remote_url("ssh://git@git.corp.com:2222/group/proj")
  expect_equal(c(p$host, p$path), c("git.corp.com", "group/proj"))
  expect_true(is.na(p$port))  # an SSH port is not an API port

  p <- parse_remote_url("https://user@git.corp.com:8443/a/b/")
  expect_equal(c(p$host, p$port, p$path), c("git.corp.com", "8443", "a/b"))

  expect_null(parse_remote_url("not a remote"))
})

test_that("providers are detected from the host, the registry, then a probe", {
  withr::local_options(easygit.providers = NULL)
  expect_equal(resolve_provider("gitlab.com", probe = FALSE), "gitlab")
  expect_equal(resolve_provider("github.com", probe = FALSE), "github")
  expect_equal(resolve_provider("git.corp.com", probe = FALSE), "other")

  # The user's registry wins
  withr::local_options(easygit.providers = c("git.corp.com" = "gitlab"))
  expect_equal(resolve_provider("git.corp.com", probe = FALSE), "gitlab")
})

test_that("unknown hosts are probed once and remembered", {
  withr::local_options(easygit.providers = NULL)
  rm(list = ls(.provider_cache), envir = .provider_cache)
  seen <- mock_api(list(
    "GET /api/v4/version" = json(list(message = "401 Unauthorized"), status = 401)
  ))
  expect_equal(resolve_provider("internal-a.example.com"), "gitlab")
  expect_equal(resolve_provider("internal-a.example.com"), "gitlab")
  expect_length(seen$log, 1)  # second answer came from the cache

  mock_api(list(
    "GET /api/v4/version" = json(list(), status = 404),
    "GET /api/v3/" = json(list(current_user_url = "x"))
  ))
  expect_equal(resolve_provider("internal-b.example.com"), "github")

  mock_api(list(
    "GET /api/v4/version" = json(list(), status = 404),
    "GET /api/v3/" = json(list(), status = 404)
  ))
  expect_equal(resolve_provider("internal-c.example.com"), "other")

  httr2::local_mocked_responses(function(req) stop("offline"))
  expect_equal(resolve_provider("internal-d.example.com"), "other")
})

test_that("git.provider() registers a host for the session", {
  withr::local_options(easygit.providers = NULL)
  msgs <- all_messages(git.provider("https://Git.Corp.com/", "gitlab"))
  expect_equal(unname(getOption("easygit.providers")[["git.corp.com"]]), "gitlab")
  expect_match(msgs, "Rprofile")
  expect_error(git.provider("x.com", "bitbucket"))
})

test_that("provider_context() reads the project from the remote and explains problems", {
  repo <- local_provider_repo()
  ctx <- provider_context(repo)
  expect_equal(ctx$provider, "gitlab")
  expect_equal(ctx$path, "team/sub/project")
  expect_equal(ctx$project_id, "team%2Fsub%2Fproject")
  expect_equal(ctx$api, "https://gitlab.example.com/api/v4")
  expect_equal(ctx$branch, "main")

  testthat::local_mocked_bindings(auth_token = function(host) NULL)
  expect_error(provider_context(repo), "git.auth")

  testthat::local_mocked_bindings(
    auth_token = function(host) list(token = "t", source = "x"),
    resolve_provider = function(host, probe = TRUE) "other"
  )
  expect_error(provider_context(repo), "git.provider")

  bare <- local_repo()
  expect_error(provider_context(bare), "no remote")
})

test_that("a project can be named directly without cloning it", {
  withr::local_options(easygit.providers = c("git.corp.com" = "gitlab"))
  testthat::local_mocked_bindings(auth_token = function(host) list(token = "t", source = "x"))
  ctx <- provider_context(tempfile(), remote = "https://git.corp.com:8443/team/proj.git")
  expect_equal(ctx$authority, "git.corp.com:8443")
  expect_equal(ctx$api, "https://git.corp.com:8443/api/v4")
  expect_true(is.na(ctx$branch))
})

test_that("with remotes on several servers easygit asks once, then remembers", {
  repo <- local_repo()
  quiet(git.remote_add("https://gitlab.example.com/team/proj.git", name = "origin", repo = repo))
  quiet(git.remote_add("https://github.com/me/proj.git", name = "github", repo = repo))
  rm(list = ls(.remote_choice), envir = .remote_choice)

  # Unattended: fall back to the default remote and say so
  withr::local_options(easygit.interactive = FALSE)
  expect_match(all_messages(src <- remote_source(repo)), "several servers")
  expect_equal(src$host, "gitlab.example.com")

  # A person picks "github" (listed first, alphabetically); the choice sticks
  local_answers("1")
  quiet(src <- remote_source(repo))
  expect_equal(src$host, "github.com")
  withr::local_options(easygit.interactive = FALSE)
  expect_equal(remote_source(repo)$host, "github.com")

  # An explicit `remote` always wins
  expect_equal(remote_source(repo, remote = "origin")$host, "gitlab.example.com")
  expect_error(remote_source(repo, remote = "nope"), "No remote called")
})

test_that("git.remote_use() sets the remote and rejects unknown names", {
  repo <- local_repo()
  quiet(git.remote_add("https://gitlab.example.com/team/proj.git", name = "origin", repo = repo))
  quiet(git.remote_add("https://github.com/me/proj.git", name = "github", repo = repo))
  rm(list = ls(.remote_choice), envir = .remote_choice)
  withr::local_options(easygit.interactive = FALSE)

  expect_match(all_messages(git.remote_use("github", repo = repo)), "github")
  expect_equal(remote_source(repo)$host, "github.com")
  expect_error(git.remote_use("nope", repo = repo), "No remote called")

  local_answers("2")  # "origin", the GitLab one
  quiet(git.remote_use(repo = repo))
  expect_equal(remote_source(repo)$host, "gitlab.example.com")
  expect_error(git.remote_use(repo = local_repo()), "no remotes")
})

test_that("choose_option() validates input and refuses unattended", {
  withr::local_options(easygit.interactive = FALSE)
  expect_error(choose_option("Which?", c("a", "b")), "Name one explicitly")

  local_answers("9", "x", "2")
  expect_equal(quiet(choose_option("Which?", c("a", "b"))), 2L)
  local_answers("")
  expect_error(quiet(choose_option("Which?", c("a", "b"))), "Cancelled")
})

test_that("git.auth() with no host uses the project's server, or offers a menu", {
  withr::local_options(easygit.interactive = TRUE, easygit.providers = NULL)
  testthat::local_mocked_bindings(current_credential_helper = function() "manager")
  stored <- NULL
  testthat::local_mocked_bindings(
    auth_token = function(host) NULL,
    store_credential = function(host) {
      stored <<- host
      invisible(TRUE)
    },
    browse_url = function(url) NULL,
    api_user = function(...) list(ok = TRUE, user = "me")
  )

  testthat::local_mocked_bindings(repo_hosts = function() "gitlab.example.com")
  local_answers("n")  # do not open the browser
  msgs <- all_messages(git.auth(check = FALSE))
  expect_equal(stored, "gitlab.example.com")
  expect_match(msgs, "server of this project")

  # No project: pick from the list (github.com is #1) ...
  testthat::local_mocked_bindings(repo_hosts = function() character())
  local_answers("1", "n")
  quiet(git.auth(check = FALSE))
  expect_equal(stored, "github.com")

  # ... or type a different server
  local_answers("3", "git.corp.com", "n")  # "Another server..." is the last option
  quiet(git.auth(check = FALSE))
  expect_equal(stored, "git.corp.com")
})

test_that("git.auth_remove() with no host chooses among signed-in servers", {
  removed <- NULL
  testthat::local_mocked_bindings(
    auth_token = function(host) if (host %in% c("github.com", "gitlab.com")) list(token = "t", source = "Git credential manager") else NULL,
    remove_credential = function(host) {
      removed <<- host
      invisible(TRUE)
    },
    repo_hosts = function() character()
  )
  local_answers("2", "y")
  quiet(git.auth_remove())
  expect_equal(removed, "gitlab.com")

  testthat::local_mocked_bindings(auth_token = function(host) NULL)
  expect_error(git.auth_remove(), "not signed in")
})

test_that("api_call() turns HTTP failures into explanations", {
  repo <- local_provider_repo()
  ctx <- provider_context(repo)
  mock_api(list("GET /x" = json(list(message = "401 Unauthorized"), status = 401)))
  expect_error(api_call(ctx, "/x"), "git.auth")
  mock_api(list("GET /x" = json(list(message = "403 Forbidden"), status = 403)))
  expect_error(api_call(ctx, "/x"), "lacks permission")
  mock_api(list("GET /x" = json(list(message = "404 Not found"), status = 404)))
  expect_error(api_call(ctx, "/x"), "do not have access")
  mock_api(list("GET /x" = json(list(), status = 429)))
  expect_error(api_call(ctx, "/x"), "Rate limited")
  httr2::local_mocked_responses(function(req) stop("connection refused"))
  expect_error(api_call(ctx, "/x"), "Could not reach")
})

test_that("api_call() signs requests per provider and never echoes the token", {
  repo <- local_provider_repo(token = "glpat-very-secret")
  ctx <- provider_context(repo)
  seen <- mock_api(list("GET /ok" = json(list(a = 1))))
  api_call(ctx, "/ok")
  expect_equal(seen$log[[1]]$token, "glpat-very-secret")

  mock_api(list("GET /x" = json(list(message = "boom"), status = 500)))
  err <- tryCatch(api_call(ctx, "/x"), error = function(e) conditionMessage(e))
  expect_false(grepl("glpat-very-secret", err, fixed = TRUE))
})

test_that("api_list() pages through results up to n", {
  repo <- local_provider_repo()
  ctx <- provider_context(repo)
  # The server holds 160 records, served 100 per page
  page <- function(req) {
    p <- as.integer(sub(".*page=([0-9]+).*", "\\1", req$url))
    json(lapply(seq_len(if (p == 1) 100 else 60), function(i) list(id = (p - 1) * 100 + i)))
  }
  seen <- mock_api(list("GET /things" = page))
  items <- api_list(ctx, "/things", n = 150)
  expect_length(items, 150)
  expect_length(seen$log, 2)
  expect_equal(items[[150]]$id, 150)

  # Asking for fewer needs only one request
  seen <- mock_api(list("GET /things" = page))
  expect_length(api_list(ctx, "/things", n = 20), 20)
  expect_length(seen$log, 1)
  expect_match(seen$log[[1]]$url, "per_page=20")
})

test_that("status vocabularies are normalised across providers", {
  expect_equal(
    norm_status("gitlab", c("success", "failed", "running", "created", "canceled", "skipped", "manual", "weird")),
    c("success", "failed", "running", "pending", "canceled", "skipped", "manual", "other")
  )
  expect_equal(
    norm_status("github", c("completed", "completed", "completed", "in_progress", "queued", "completed"),
      c("success", "failure", "cancelled", NA, NA, "timed_out")),
    c("success", "failed", "canceled", "running", "pending", "failed")
  )
})

test_that("timestamps parse in the formats providers use", {
  expect_equal(as_time("2026-11-20T10:00:00Z"), as.POSIXct("2026-11-20 10:00:00", tz = "UTC"))
  expect_equal(as_time("2026-11-20T10:00:00.123Z"), as.POSIXct("2026-11-20 10:00:00", tz = "UTC"))
  expect_equal(as_time("2026-11-20T11:00:00.000+01:00"), as.POSIXct("2026-11-20 10:00:00", tz = "UTC"))
  expect_true(is.na(as_time(NA_character_)))
})

test_that("git.project() and git.browse() work for GitLab and GitHub", {
  repo <- local_provider_repo()
  mock_api(list("GET /projects/team%2Fsub%2Fproject" = json(list(
    default_branch = "develop", visibility = "internal", web_url = "https://gitlab.example.com/team/sub/project"
  ))))
  p <- git.project()
  expect_equal(p$default_branch, "develop")
  expect_equal(p$visibility, "internal")
  expect_equal(p$provider, "gitlab")

  opened <- NULL
  testthat::local_mocked_bindings(browse_url = function(url) opened <<- url)
  quiet(git.browse("pipelines"))
  expect_equal(opened, "https://gitlab.example.com/team/sub/project/-/pipelines")
  quiet(git.browse("mrs"))
  expect_equal(opened, "https://gitlab.example.com/team/sub/project/-/merge_requests")
  quiet(git.browse("branch"))
  expect_equal(opened, "https://gitlab.example.com/team/sub/project/-/tree/main")
  quiet(git.browse())
  expect_equal(opened, "https://gitlab.example.com/team/sub/project")

  gh <- local_provider_repo("git@github.com:acme/widgets.git")
  withr::local_dir(gh)
  mock_api(list("GET /repos/acme/widgets" = json(list(default_branch = "main", private = TRUE, html_url = "https://github.com/acme/widgets"))))
  p <- git.project()
  expect_equal(p$visibility, "private")
  quiet(git.browse("pipelines"))
  expect_equal(opened, "https://github.com/acme/widgets/actions")
  quiet(git.browse("mrs"))
  expect_equal(opened, "https://github.com/acme/widgets/pulls")
})
