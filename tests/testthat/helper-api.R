# Helpers for testing the GitLab / GitHub API layer without a network.

# The method a request will use. httr2::req_get_method() only exists from
# httr2 1.2.0, and DESCRIPTION allows 1.0.0, so read it the way httr2 decides:
# an explicit method if one was set, otherwise POST with a body and GET without.
request_method <- function(req) {
  if (!is.null(req$method)) {
    return(req$method)
  }
  if (is.null(req$body)) "GET" else "POST"
}

# Route mocked HTTP requests. `routes` is a named list: names are
# "METHOD url-fragment", values are httr2 responses or functions(req).
# Earlier routes win, so list specific ones first. Returns an environment whose
# `log` records every request that was made.
mock_api <- function(routes, env = parent.frame()) {
  seen <- new.env()
  seen$log <- list()
  httr2::local_mocked_responses(
    function(req) {
      method <- request_method(req)
      url <- req$url
      body <- tryCatch(req$body$data, error = function(e) NULL)
      seen$log[[length(seen$log) + 1L]] <- list(
        method = method,
        url = url,
        body = body,
        token = req$headers[["PRIVATE-TOKEN"]]
      )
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
  httr2::response(
    status_code = status,
    headers = list(`Content-Type` = "text/plain"),
    body = charToRaw(text)
  )
}

# A repository whose origin is on an internal GitLab, signed in with a fake token.
local_provider_repo <- function(
  url = "https://gitlab.example.com/team/sub/project.git",
  token = "glpat-fake-token",
  env = parent.frame()
) {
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
    id = id,
    iid = iid,
    project_id = 1,
    status = status,
    source = "push",
    ref = ref,
    sha = "abcdef1234567890abcdef",
    web_url = paste0(
      "https://gitlab.example.com/team/sub/project/-/pipelines/",
      id
    ),
    created_at = format(Sys.time() - 600, "%Y-%m-%dT%H:%M:%S.123Z", tz = "UTC"),
    updated_at = format(Sys.time() - 300, "%Y-%m-%dT%H:%M:%S.456Z", tz = "UTC")
  )
}

gl_job <- function(
  id,
  name,
  stage,
  status,
  allow_failure = FALSE,
  artifact = NULL
) {
  job <- list(
    id = id,
    name = name,
    stage = stage,
    status = status,
    allow_failure = allow_failure,
    started_at = "2026-11-20T10:00:00.000Z",
    finished_at = "2026-11-20T10:01:30.000Z",
    duration = 90.5,
    web_url = paste0("https://gitlab.example.com/team/sub/project/-/jobs/", id)
  )
  if (!is.null(artifact)) {
    job$artifacts_file <- list(filename = artifact, size = 2500000)
    job$artifacts_expire_at <- "2999-01-01T00:00:00.000Z"
  }
  job
}

gh_run <- function(
  id = 5001,
  conclusion = "failure",
  status = "completed",
  branch = "main"
) {
  list(
    id = id,
    name = "CI",
    run_number = 42,
    status = status,
    conclusion = conclusion,
    head_branch = branch,
    head_sha = "1234567abcdef",
    event = "push",
    actor = list(login = "octocat"),
    created_at = "2026-11-20T10:00:00Z",
    updated_at = "2026-11-20T10:05:00Z",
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

# Shared by the sign-in tests ---------------------------------------------------------

# A computer where everything works. Override any piece by naming it in `...`.
# Nothing here can reach a real credential store, the gh CLI, or a browser.
mock_auth_world <- function(..., env = parent.frame()) {
  defaults <- list(
    git_available = function() TRUE,
    identity_configured = function() TRUE,
    current_credential_helper = function() "manager",
    ssh_public_keys = function() character(),
    repo_hosts = function() character(),
    gh_cli_token = function(host) NULL,
    open_token_page = function(host, provider) NULL,
    host_reachable = function(host) TRUE,
    has_token_already = function(host) FALSE,
    # Never show the "where to keep it" menu unless a test is about that menu
    choose_keep = function(keep) if (identical(keep, "ask")) "git" else keep,
    pause_step = function() invisible(""),
    # Credential stores: harmless by default. A test that cares overrides them.
    store_credential = function(host) invisible(TRUE),
    store_token = function(host, user, token) invisible(TRUE),
    remove_credential = function(host) invisible(TRUE),
    auth_token = function(host) {
      list(
        token = paste0("tok-secret-", strrep("x", 30)),
        source = "Git credential manager"
      )
    },
    api_user = function(host, provider, token) {
      list(ok = TRUE, user = "octocat", scopes = c("repo", "workflow"))
    }
  )
  mocks <- utils::modifyList(defaults, list(...))
  do.call(testthat::local_mocked_bindings, c(mocks, list(.env = env)))
  withr::local_options(
    easygit.interactive = TRUE,
    easygit.providers = NULL,
    .local_envir = env
  )
  invisible(mocks)
}

# Returns NULL the first time it is asked about a host, then a working token:
# "nothing stored yet" followed by "stored by the sign-in flow".
token_after_first_ask <- function(source = "Git credential manager") {
  state <- new.env()
  state$asked <- 0L
  function(host) {
    state$asked <- state$asked + 1L
    if (state$asked == 1L) {
      NULL
    } else {
      list(token = paste0("new-secret-", strrep("y", 30)), source = source)
    }
  }
}

# Collapse the line wrapping cli adds, so a long message can be matched as one phrase
flat <- function(x) gsub("[[:space:]]+", " ", x)

# Pretend to be signed in to every server, with no project to talk about.
local_signed_in <- function(token = "glpat-fake-token", env = parent.frame()) {
  testthat::local_mocked_bindings(
    auth_token = function(host) list(token = token, source = "test"),
    .env = env
  )
}

# An empty bare repository to stand in for a freshly created server project.
local_bare_remote <- function(env = parent.frame()) {
  path <- tempfile("easygit-newproject-")
  gert::git_init(path, bare = TRUE)
  withr::defer(unlink(path, recursive = TRUE, force = TRUE), envir = env)
  gsub("\\", "/", path, fixed = TRUE)
}

gl_new_project <- function(
  path = "team/analysis",
  clone = "https://gitlab.example.com/team/analysis.git",
  visibility = "private"
) {
  list(
    id = 42,
    path_with_namespace = path,
    web_url = paste0("https://gitlab.example.com/", path),
    http_url_to_repo = clone,
    visibility = visibility,
    default_branch = NULL
  )
}

gh_new_repo <- function(
  full_name = "me/analysis",
  clone = "https://github.com/me/analysis.git",
  private = TRUE
) {
  list(
    full_name = full_name,
    html_url = paste0("https://github.com/", full_name),
    clone_url = clone,
    private = private,
    default_branch = "main"
  )
}
