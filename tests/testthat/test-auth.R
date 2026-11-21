test_that("hosts and providers are parsed from the many shapes URLs take", {
  expect_equal(clean_host("https://github.com/user/repo.git"), "github.com")
  expect_equal(clean_host("git@gitlab.com:user/repo.git"), "gitlab.com")
  expect_equal(clean_host("https://user@git.corp.example.com:8443/x"), "git.corp.example.com")
  expect_equal(clean_host("GitHub.com"), "github.com")
  expect_true(is.na(host_from_url("")))

  expect_equal(provider_for("github.com"), "github")
  expect_equal(provider_for("github.mycompany.com"), "github")
  expect_equal(provider_for("gitlab.example.org"), "gitlab")
  expect_equal(provider_for("git.mycompany.com"), "other")
})

test_that("API endpoints and token pages follow the provider", {
  expect_equal(api_base("github.com", "github"), "https://api.github.com")
  expect_equal(api_base("ghe.corp.com", "github"), "https://ghe.corp.com/api/v3")
  expect_equal(api_base("gitlab.com", "gitlab"), "https://gitlab.com/api/v4")
  expect_true(is.na(api_base("git.corp.com", "other")))
  expect_match(token_page("github.com", "github"), "^https://github.com/settings/tokens/new")
  expect_match(token_page("gitlab.com", "gitlab"), "personal_access_tokens")
  expect_true(is.na(token_page("git.corp.com", "other")))
})

test_that("auth_token() prefers environment variables, then the credential store", {
  withr::local_envvar(GITHUB_PAT = "", GITHUB_TOKEN = "", GH_TOKEN = "")
  testthat::local_mocked_bindings(stored_credential = function(host) NULL)
  expect_null(auth_token("github.com"))

  testthat::local_mocked_bindings(
    stored_credential = function(host) list(username = "me", password = "stored-secret")
  )
  tok <- auth_token("github.com")
  expect_equal(tok$source, "Git credential manager")

  withr::local_envvar(GITHUB_PAT = "env-secret")
  tok <- auth_token("github.com")
  expect_equal(tok$token, "env-secret")
  expect_match(tok$source, "environment variable GITHUB_PAT")

  withr::local_envvar(GITLAB_TOKEN = "gl-secret", GITLAB_PAT = "")
  expect_match(auth_token("gitlab.com")$source, "GITLAB_TOKEN")
})

test_that("api_user() interprets the provider's answer", {
  skip_if_not_installed("httr2", "1.0.0")
  reply <- function(status, body) httr2::response_json(status, body = body)
  httr2::local_mocked_responses(list(reply(200, list(login = "octocat"))))
  res <- api_user("github.com", "github", "tok")
  expect_true(res$ok)
  expect_equal(res$user, "octocat")

  httr2::local_mocked_responses(list(reply(401, list(message = "Bad credentials"))))
  expect_false(api_user("github.com", "github", "tok")$ok)

  httr2::local_mocked_responses(list(reply(500, list())))
  expect_true(is.na(api_user("github.com", "github", "tok")$ok))

  httr2::local_mocked_responses(list(reply(200, list(username = "tanuki"))))
  expect_equal(api_user("gitlab.com", "gitlab", "tok")$user, "tanuki")

  httr2::local_mocked_responses(function(req) stop("network down"))
  expect_true(is.na(api_user("github.com", "github", "tok")$ok))

  expect_true(is.na(api_user("git.corp.com", "other", "tok")$ok))
})

test_that("git.auth_status() summarizes hosts and never reveals tokens", {
  secret <- "ghp_SUPERSECRETTOKENVALUE"
  testthat::local_mocked_bindings(
    auth_token = function(host) {
      if (host == "github.com") list(token = secret, source = "Git credential manager") else NULL
    },
    api_user = function(host, provider, token) list(ok = TRUE, user = "octocat"),
    repo_hosts = function() character(),
    ssh_public_keys = function() character()
  )
  st <- git.auth_status()
  expect_s3_class(st, "tbl_df")
  expect_equal(st$host, c("github.com", "gitlab.com"))
  expect_equal(st$credential, c(TRUE, FALSE))
  expect_equal(st$user[1], "octocat")
  expect_true(st$valid[1])
  expect_false(any(grepl(secret, unlist(st))))

  printed <- paste(capture.output(print(st)), collapse = "\n")
  expect_match(printed, "signed in as octocat")
  expect_match(printed, "no credential")
  expect_false(grepl(secret, printed, fixed = TRUE))
})

test_that("git.auth_status() flags rejected and unverified credentials", {
  testthat::local_mocked_bindings(
    auth_token = function(host) list(token = "t", source = "environment variable GITHUB_PAT"),
    repo_hosts = function() character(),
    ssh_public_keys = function() "~/.ssh/id_ed25519.pub"
  )
  testthat::local_mocked_bindings(api_user = function(...) list(ok = FALSE, user = NA_character_))
  printed <- paste(capture.output(print(git.auth_status("github.com"))), collapse = "\n")
  expect_match(printed, "rejected")
  expect_match(printed, "SSH key exists")

  testthat::local_mocked_bindings(api_user = function(...) list(ok = NA, user = NA_character_))
  expect_match(paste(capture.output(print(git.auth_status("github.com"))), collapse = ""), "not verified")

  st <- git.auth_status("github.com", check = FALSE)
  expect_true(is.na(st$valid))
})

test_that("git.auth_status() includes hosts from the current repository", {
  testthat::local_mocked_bindings(
    auth_token = function(host) NULL,
    repo_hosts = function() "git.corp.example.com",
    ssh_public_keys = function() character()
  )
  expect_true("git.corp.example.com" %in% git.auth_status()$host)
})

test_that("repo_hosts() reads remotes of the working repository", {
  repo <- local_repo()
  quiet(git.remote_add("git@git.corp.example.com:team/proj.git", repo = repo))
  withr::local_dir(repo)
  expect_equal(repo_hosts(), "git.corp.example.com")
})

test_that("git.auth() cannot run unattended and points at environment variables", {
  withr::local_options(easygit.interactive = FALSE)
  expect_error(git.auth(), "GITHUB_PAT")
  expect_error(git.auth("gitlab.com"), "GITLAB_PAT")
})

test_that("git.auth(method = 'ssh') shows only the public key", {
  withr::local_options(easygit.interactive = TRUE)
  testthat::local_mocked_bindings(current_credential_helper = function() "manager")
  dir <- withr::local_tempdir()
  pub <- file.path(dir, "id_ed25519.pub")
  writeLines("ssh-ed25519 AAAAPUBLICKEY comment", pub)
  testthat::local_mocked_bindings(
    ssh_public_keys = function() pub,
    browse_url = function(url) NULL
  )
  local_answers("n")
  out <- capture.output(msgs <- all_messages(git.auth("github.com", method = "ssh")))
  expect_true(any(grepl("AAAAPUBLICKEY", out)))
  expect_match(msgs, "settings/ssh/new")

  testthat::local_mocked_bindings(ssh_public_keys = function() character())
  expect_match(all_messages(git.auth("github.com", method = "ssh")), "No SSH key")
})

test_that("git.auth_remove() removes stored credentials but not environment ones", {
  removed <- NULL
  testthat::local_mocked_bindings(
    auth_token = function(host) list(token = "t", source = "Git credential manager"),
    remove_credential = function(host) {
      removed <<- host
      invisible(TRUE)
    }
  )
  withr::local_options(easygit.interactive = FALSE)
  expect_error(git.auth_remove("github.com"), "needs a human")
  expect_null(removed)

  local_answers("y")
  quiet(git.auth_remove("github.com"))
  expect_equal(removed, "github.com")

  testthat::local_mocked_bindings(
    auth_token = function(host) list(token = "t", source = "environment variable GITHUB_PAT")
  )
  expect_error(git.auth_remove("github.com", confirm = FALSE), "environment variable")

  testthat::local_mocked_bindings(auth_token = function(host) NULL)
  expect_match(all_messages(git.auth_remove("github.com")), "Nothing to remove")
})

test_that("a missing credential store is detected and set up on request", {
  set_to <- NULL
  helper <- character()
  testthat::local_mocked_bindings(
    current_credential_helper = function() helper,
    set_credential_helper = function(value) {
      set_to <<- value
      helper <<- value
      invisible(value)
    }
  )

  # Something already configured: nothing to do, nothing asked
  helper <- "manager"
  expect_equal(ensure_credential_helper(windows = FALSE), "manager")
  expect_null(set_to)

  # Nothing configured, unattended: refuse rather than guess
  helper <- character()
  withr::local_options(easygit.interactive = FALSE)
  expect_error(quiet(ensure_credential_helper(windows = FALSE)), "Name one explicitly")

  # Memory cache (option 1)
  local_answers("1")
  quiet(ensure_credential_helper(windows = FALSE))
  expect_equal(set_to, "cache --timeout=28800")

  # Plain-text file (option 2) needs a second, explicit yes
  helper <- character()
  set_to <- NULL
  local_answers("2", "n")
  expect_error(quiet(ensure_credential_helper(windows = FALSE)), "Canceled")
  expect_null(set_to)
  local_answers("2", "y")
  msgs <- all_messages(ensure_credential_helper(windows = FALSE))
  expect_equal(set_to, "store")
  expect_match(msgs, "git-credentials")

  # Neither (option 3): explain the alternatives and change nothing
  helper <- character()
  set_to <- NULL
  local_answers("3")
  expect_error(quiet(ensure_credential_helper(windows = FALSE)), "GITLAB_PAT")
  expect_null(set_to)
})

test_that("on Windows a missing credential manager points at the Git installer", {
  testthat::local_mocked_bindings(current_credential_helper = function() character())
  expect_error(quiet(ensure_credential_helper(windows = TRUE)), "Credential Manager")
})

test_that("git.auth_status() reports the state of credential storage", {
  testthat::local_mocked_bindings(
    auth_token = function(host) NULL,
    repo_hosts = function() character(),
    ssh_public_keys = function() character(),
    current_credential_helper = function() character()
  )
  out <- paste(capture.output(print(git.auth_status())), collapse = "\n")
  expect_match(out, "No credential storage is configured")

  testthat::local_mocked_bindings(current_credential_helper = function() "cache --timeout=28800")
  out <- paste(capture.output(print(git.auth_status())), collapse = "\n")
  expect_match(out, "Credential storage: cache")
})

test_that("current_credential_helper() reads Git's configuration", {
  helpers <- current_credential_helper()
  expect_type(helpers, "character")
})

# The guided sign-in ----------------------------------------------------------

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
    auth_token = function(host) list(token = "tok-secret", source = "Git credential manager"),
    api_user = function(host, provider, token) {
      list(ok = TRUE, user = "octocat", scopes = c("repo", "workflow"))
    }
  )
  mocks <- utils::modifyList(defaults, list(...))
  do.call(testthat::local_mocked_bindings, c(mocks, list(.env = env)))
  withr::local_options(easygit.interactive = TRUE, easygit.providers = NULL, .local_envir = env)
  invisible(mocks)
}

# Returns NULL the first time it is asked about a host, then a working token:
# "nothing stored yet" followed by "stored by the sign-in flow".
token_after_first_ask <- function(source = "Git credential manager") {
  asked <- 0L
  function(host) {
    asked <<- asked + 1L
    if (asked == 1L) NULL else list(token = "new-secret", source = source)
  }
}

test_that("git.auth_check() is a read-only checklist", {
  mock_auth_world()
  chk <- git.auth_check("github.com")
  expect_s3_class(chk, "tbl_df")
  expect_equal(chk$id, c("git", "identity", "storage", "token", "valid", "scopes", "ssh"))
  expect_true(all(chk$ok[chk$required]))
  out <- paste(capture.output(print(chk)), collapse = "\n")
  expect_match(out, "signed in as octocat")
  expect_false(grepl("tok-secret", out, fixed = TRUE))
  expect_false(any(grepl("tok-secret", unlist(chk), fixed = TRUE)))
})

test_that("git.auth_check() explains each thing that is missing", {
  mock_auth_world(
    git_available = function() FALSE,
    identity_configured = function() FALSE,
    current_credential_helper = function() character(),
    auth_token = function(host) NULL
  )
  chk <- git.auth_check("gitlab.com")
  expect_equal(chk$ok[chk$id %in% c("git", "identity", "storage", "token")], rep(FALSE, 4))
  expect_true(all(is.na(chk$ok[chk$id %in% c("valid", "scopes")])))
  out <- paste(capture.output(print(chk)), collapse = "\n")
  expect_match(out, "git-scm.com")
  expect_match(out, "git.auth(\"gitlab.com\")", fixed = TRUE)
})

test_that("a token from an environment variable does not need credential storage", {
  mock_auth_world(
    current_credential_helper = function() character(),
    auth_token = function(host) list(token = "t", source = "environment variable GITLAB_PAT")
  )
  chk <- git.auth_check("gitlab.com")
  expect_false(chk$required[chk$id == "storage"])
})

test_that("git.auth() stops at once when everything already works", {
  stored <- FALSE
  mock_auth_world(store_credential = function(host) stored <<- TRUE)
  local_answers(NA_character_)  # any question would fail the test
  out <- capture.output(msgs <- all_messages(res <- git.auth("github.com")))
  expect_equal(res, "github.com")
  expect_match(msgs, "all set", ignore.case = TRUE)
  expect_false(stored)
  expect_match(paste(out, collapse = ""), "signed in as octocat")
})

test_that("git.auth() creates a token when there is none, then checks again", {
  calls <- new.env()
  mock_auth_world(
    auth_token = token_after_first_ask(),
    open_token_page = function(host, provider) calls$opened <- host,
    store_credential = function(host) calls$stored <- host
  )
  out <- capture.output(msgs <- all_messages(git.auth("github.com")))
  expect_equal(calls$opened, "github.com")
  expect_equal(calls$stored, "github.com")
  all_out <- paste(c(out, msgs), collapse = "\n")
  expect_match(all_out, "none found")
  expect_match(all_out, "All set")
  expect_false(grepl("new-secret", all_out, fixed = TRUE))
})

test_that("git.auth() offers to reuse the GitHub CLI sign-in instead of a new token", {
  saved <- NULL
  mock_auth_world(
    auth_token = token_after_first_ask(),
    gh_cli_token = function(host) "gh-secret",
    store_token = function(host, user, token) saved <<- list(host = host, user = user, token = token),
    store_credential = function(host) stop("should not ask for a new token"),
    open_token_page = function(host, provider) stop("should not open the browser")
  )
  local_answers("y")
  out <- capture.output(msgs <- all_messages(git.auth("github.com")))
  expect_equal(saved$host, "github.com")
  expect_equal(saved$user, "octocat")
  expect_equal(saved$token, "gh-secret")
  all_out <- paste(c(out, msgs), collapse = "\n")
  expect_match(all_out, "GitHub CLI")
  expect_false(grepl("gh-secret", all_out, fixed = TRUE))
})

test_that("declining the GitHub CLI sign-in falls back to a new token", {
  opened <- FALSE
  stored <- FALSE
  mock_auth_world(
    auth_token = token_after_first_ask(),
    gh_cli_token = function(host) "gh-secret",
    open_token_page = function(host, provider) opened <<- TRUE,
    store_credential = function(host) stored <<- TRUE,
    store_token = function(...) stop("must not copy the gh token after a no")
  )
  local_answers("n")
  quiet(capture.output(git.auth("github.com")))
  expect_true(opened)
  expect_true(stored)
})

test_that("the GitHub CLI sign-in is not offered when it lacks the needed permissions", {
  stored <- FALSE
  mock_auth_world(
    auth_token = token_after_first_ask(),
    gh_cli_token = function(host) "gh-weak",
    api_user = function(host, provider, token) list(ok = TRUE, user = "octocat", scopes = "gist"),
    store_token = function(...) stop("a token without repo access must not be copied"),
    store_credential = function(host) stored <<- TRUE
  )
  quiet(capture.output(git.auth("github.com")))
  expect_true(stored)
})

test_that("git.auth() replaces a token the server rejects", {
  stored <- FALSE
  mock_auth_world(
    api_user = function(host, provider, token) list(ok = FALSE, user = NA_character_, scopes = NA_character_),
    store_credential = function(host) stored <<- TRUE
  )
  out <- capture.output(msgs <- all_messages(git.auth("gitlab.com")))
  expect_true(stored)
  expect_match(paste(c(out, msgs), collapse = "\n"), "rejected")
})

test_that("git.auth() asks for a new token when permissions are missing", {
  stored <- FALSE
  mock_auth_world(
    api_user = function(host, provider, token) {
      list(ok = TRUE, user = "octocat", scopes = c("gist", "read:org"))
    },
    store_credential = function(host) stored <<- TRUE
  )
  out <- capture.output(msgs <- all_messages(git.auth("github.com")))
  all_out <- paste(c(out, msgs), collapse = "\n")
  expect_match(all_out, "missing: repo")
  expect_match(all_out, "lacks permissions")
  expect_true(stored)
})

test_that("git.auth() collects name and email when Git has none", {
  set <- NULL
  configured <- FALSE
  mock_auth_world(
    identity_configured = function() configured,
    git.identity = function(name, email, ...) {
      set <<- c(name, email)
      configured <<- TRUE
    }
  )
  local_answers("Ada Lovelace", "ada@example.com")
  quiet(capture.output(git.auth("github.com")))
  expect_equal(set, c("Ada Lovelace", "ada@example.com"))

  configured <- FALSE
  set <- NULL
  local_answers("Ada", "not-an-email")
  expect_error(quiet(capture.output(git.auth("github.com"))), "both needed")
  expect_null(set)
})

test_that("git.auth() sets up credential storage before it asks for a token", {
  order <- character()
  helper <- character()
  mock_auth_world(
    auth_token = token_after_first_ask(),
    current_credential_helper = function() helper,
    ensure_credential_helper = function(...) {
      if (length(helper) == 0) {  # a no-op once storage exists, as in the real function
        order <<- c(order, "helper")
        helper <<- "cache"
      }
    },
    store_credential = function(host) order <<- c(order, "store")
  )
  quiet(capture.output(git.auth("github.com")))
  expect_equal(order, c("helper", "store"))
})

test_that("git.auth() reports a storage failure with guidance", {
  mock_auth_world(
    auth_token = function(host) NULL,
    store_credential = function(host) stop("no helper")
  )
  expect_error(quiet(capture.output(git.auth("github.com"))), "credential helper")
})

test_that("git.auth() cannot fix a missing Git program", {
  mock_auth_world(git_available = function() FALSE)
  expect_error(quiet(capture.output(git.auth("github.com"))), "git-scm.com")
})

test_that("scope_status() judges permissions per provider", {
  expect_true(scope_status("github", c("repo", "workflow"))$ok)
  expect_match(scope_status("github", "repo")$detail, "workflow to start workflows")
  expect_false(scope_status("github", c("gist", "read:org"))$ok)
  expect_false(scope_status("github", character(0))$ok)         # a token with no scopes at all
  expect_true(is.na(scope_status("github", NA_character_)$ok))  # fine-grained: cannot tell
  expect_true(scope_status("gitlab", c("api", "write_repository"))$ok)
  expect_match(scope_status("gitlab", "api")$detail, "write_repository to push")
  expect_false(scope_status("gitlab", "read_api")$ok)
  expect_true(is.na(scope_status("other", "x")$ok))
})

test_that("api_user() reads token scopes from GitHub's header and GitLab's endpoint", {
  gh <- httr2::response(
    status_code = 200,
    headers = list(`Content-Type` = "application/json", `X-OAuth-Scopes` = "repo, workflow"),
    body = charToRaw('{"login":"octocat"}')
  )
  mock_api(list("GET /user" = gh))
  expect_equal(api_user("github.com", "github", "t")$scopes, c("repo", "workflow"))

  # Fine-grained tokens send no header: unknown, not "no permissions"
  mock_api(list("GET /user" = json(list(login = "octocat"))))
  expect_true(is.na(api_user("github.com", "github", "t")$scopes))

  mock_api(list(
    "GET /personal_access_tokens/self" = json(list(scopes = list("api", "read_repository"))),
    "GET /user" = json(list(username = "tanuki"))
  ))
  res <- api_user("gitlab.com", "gitlab", "t")
  expect_equal(res$user, "tanuki")
  expect_equal(res$scopes, c("api", "read_repository"))

  # An older GitLab without that endpoint
  mock_api(list(
    "GET /personal_access_tokens/self" = json(list(message = "404"), status = 404),
    "GET /user" = json(list(username = "tanuki"))
  ))
  expect_true(is.na(api_user("gitlab.com", "gitlab", "t")$scopes))
})

test_that("open_token_page() uses usethis for github.com and the server's page otherwise", {
  withr::local_options(easygit.interactive = TRUE, easygit.use_usethis = FALSE)
  opened <- NULL
  testthat::local_mocked_bindings(browse_url = function(url) opened <<- url)
  local_answers("y")
  quiet(open_token_page("github.com", "github"))
  expect_match(opened, "github.com/settings/tokens/new")

  local_answers("y")
  quiet(open_token_page("git.corp.com", "gitlab"))
  expect_match(opened, "git.corp.com/-/user_settings/personal_access_tokens")

  local_answers("n")
  msgs <- all_messages(open_token_page("git.corp.com", "gitlab"))
  expect_match(msgs, "Open this yourself")
  msgs <- all_messages(open_token_page("git.corp.com", "other"))
  expect_match(msgs, "account settings")

  skip_if_not_installed("usethis")
  withr::local_options(easygit.use_usethis = TRUE)
  used <- NULL
  testthat::local_mocked_bindings(
    create_github_token = function(scopes, description, ...) used <<- scopes,
    .package = "usethis"
  )
  local_answers("y")
  quiet(open_token_page("github.com", "github"))
  expect_true(all(c("repo", "workflow") %in% used))
})

test_that("gh_cli_token() returns a token string or NULL, never an error", {
  tok <- gh_cli_token("no-such-host.invalid")
  expect_true(is.null(tok) || (is.character(tok) && length(tok) == 1))
})

test_that("git.auth() with no host uses the project's server, or offers a menu", {
  stored <- NULL
  mock_auth_world(
    auth_token = token_after_first_ask(),
    store_credential = function(host) stored <<- host,
    repo_hosts = function() "gitlab.example.com"
  )
  msgs <- all_messages(capture.output(git.auth()))
  expect_equal(stored, "gitlab.example.com")
  expect_match(msgs, "server of this project")

  # No project: pick from the list (github.com is #1)
  stored <- NULL
  mock_auth_world(
    auth_token = token_after_first_ask(),
    store_credential = function(host) stored <<- host
  )
  local_answers("1")
  quiet(capture.output(git.auth()))
  expect_equal(stored, "github.com")
})
