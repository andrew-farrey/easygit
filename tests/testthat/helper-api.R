# Helpers for testing the GitLab / GitHub API layer without a network.

# Route mocked HTTP requests. `routes` is a named list: names are
# "METHOD url-fragment", values are httr2 responses or functions(req).
# Earlier routes win, so list specific ones first. Returns an environment whose
# `log` records every request that was made.
mock_api <- function(routes, env = parent.frame()) {
  seen <- new.env()
  seen$log <- list()
  httr2::local_mocked_responses(
    function(req) {
      method <- httr2::req_get_method(req)
      url <- req$url
      body <- tryCatch(req$body$data, error = function(e) NULL)
      seen$log[[length(seen$log) + 1L]] <- list(method = method, url = url, body = body, token = req$headers[["PRIVATE-TOKEN"]])
      for (key in names(routes)) {
        parts <- strsplit(key, " ", fixed = TRUE)[[1]]
        if (identical(parts[1], method) && grepl(parts[2], url, fixed = TRUE)) {
          r <- routes[[key]]
          return(if (is.function(r)) r(req) else r)
        }
      }
      stop("Unexpected request in test: ", method, " ", url, call. = FALSE)
    },
    env = env
  )
  seen
}

json <- function(body, status = 200) httr2::response_json(status, body = body)

text_response <- function(text, status = 200) {
  httr2::response(status_code = status, headers = list(`Content-Type` = "text/plain"), body = charToRaw(text))
}

# A repository whose origin is on an internal GitLab, signed in with a fake token.
local_provider_repo <- function(url = "https://gitlab.example.com/team/sub/project.git",
                                token = "glpat-fake-token", env = parent.frame()) {
  repo <- local_repo(env = env)
  quiet(git.remote_add(url, repo = repo))
  withr::local_dir(repo, .local_envir = env)
  testthat::local_mocked_bindings(
    auth_token = function(host) list(token = token, source = "test"),
    .env = env
  )
  repo
}

gl_pipeline <- function(id = 101, iid = 7, status = "failed", ref = "main") {
  list(
    id = id, iid = iid, project_id = 1, status = status, source = "push", ref = ref,
    sha = "abcdef1234567890abcdef", web_url = paste0("https://gitlab.example.com/team/sub/project/-/pipelines/", id),
    created_at = format(Sys.time() - 600, "%Y-%m-%dT%H:%M:%S.123Z", tz = "UTC"),
    updated_at = format(Sys.time() - 300, "%Y-%m-%dT%H:%M:%S.456Z", tz = "UTC")
  )
}

gl_job <- function(id, name, stage, status, allow_failure = FALSE, artifact = NULL) {
  job <- list(
    id = id, name = name, stage = stage, status = status, allow_failure = allow_failure,
    started_at = "2026-11-20T10:00:00.000Z", finished_at = "2026-11-20T10:01:30.000Z", duration = 90.5,
    web_url = paste0("https://gitlab.example.com/team/sub/project/-/jobs/", id)
  )
  if (!is.null(artifact)) {
    job$artifacts_file <- list(filename = artifact, size = 2500000)
    job$artifacts_expire_at <- "2999-01-01T00:00:00.000Z"
  }
  job
}

gh_run <- function(id = 5001, conclusion = "failure", status = "completed", branch = "main") {
  list(
    id = id, name = "CI", run_number = 42, status = status, conclusion = conclusion,
    head_branch = branch, head_sha = "1234567abcdef", event = "push",
    actor = list(login = "octocat"), created_at = "2026-11-20T10:00:00Z", updated_at = "2026-11-20T10:05:00Z",
    html_url = paste0("https://github.com/acme/widgets/actions/runs/", id)
  )
}

# Each of these gets its own configuration folder, so nothing is written to the
# real one and nothing leaks between tests.
local_config <- function(env = parent.frame()) {
  withr::local_options(
    easygit.config_dir = withr::local_tempdir(.local_envir = env),
    easygit.providers = NULL,
    .local_envir = env
  )
  rm(list = ls(.provider_cache), envir = .provider_cache)
}
