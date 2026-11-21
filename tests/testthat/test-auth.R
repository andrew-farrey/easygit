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

test_that("git.auth_status() summarises hosts and never reveals tokens", {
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

test_that("git.auth() walks through token creation and verifies the result", {
  withr::local_options(easygit.interactive = TRUE)
  testthat::local_mocked_bindings(current_credential_helper = function() "manager")
  calls <- new.env()
  calls$stored <- NULL
  calls$opened <- NULL
  tokens <- list(NULL, list(token = "new-secret", source = "Git credential manager"))
  i <- 0L
  testthat::local_mocked_bindings(
    auth_token = function(host) {
      i <<- min(i + 1L, 2L)
      tokens[[i]]
    },
    store_credential = function(host) {
      calls$stored <- host
      invisible(TRUE)
    },
    browse_url = function(url) calls$opened <- url,
    api_user = function(host, provider, token) list(ok = TRUE, user = "octocat")
  )
  local_answers("y")  # open the token page
  msgs <- all_messages(res <- git.auth("github.com"))
  expect_equal(res, "github.com")
  expect_equal(calls$stored, "github.com")
  expect_match(calls$opened, "github.com/settings/tokens/new")
  expect_match(msgs, "signed in to github.com as octocat")
  expect_false(grepl("new-secret", msgs, fixed = TRUE))
})

test_that("git.auth() leaves a working credential alone unless told otherwise", {
  withr::local_options(easygit.interactive = TRUE)
  testthat::local_mocked_bindings(current_credential_helper = function() "manager")
  stored <- FALSE
  testthat::local_mocked_bindings(
    auth_token = function(host) list(token = "t", source = "Git credential manager"),
    api_user = function(...) list(ok = TRUE, user = "octocat"),
    store_credential = function(host) {
      stored <<- TRUE
      invisible(TRUE)
    }
  )
  local_answers("n")  # do not replace
  msgs <- all_messages(git.auth("github.com"))
  expect_match(msgs, "It works")
  expect_false(stored)
})

test_that("git.auth() offers a fresh token when the old one is rejected", {
  withr::local_options(easygit.interactive = TRUE)
  testthat::local_mocked_bindings(current_credential_helper = function() "manager")
  stored <- FALSE
  testthat::local_mocked_bindings(
    auth_token = function(host) list(token = "t", source = "Git credential manager"),
    api_user = function(...) list(ok = FALSE, user = NA_character_),
    store_credential = function(host) {
      stored <<- TRUE
      invisible(TRUE)
    }
  )
  local_answers("n")  # do not open the browser
  msgs <- all_messages(git.auth("github.com"))
  expect_match(msgs, "rejected")
  expect_true(stored)
})

test_that("git.auth() reports storage failures with guidance", {
  withr::local_options(easygit.interactive = TRUE)
  testthat::local_mocked_bindings(current_credential_helper = function() "manager")
  testthat::local_mocked_bindings(
    auth_token = function(host) NULL,
    store_credential = function(host) stop("no helper"),
    browse_url = function(url) NULL
  )
  local_answers("n")
  expect_error(quiet(git.auth("github.com")), "credential helper")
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
  expect_error(quiet(ensure_credential_helper(windows = FALSE)), "Cancelled")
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

test_that("git.auth() sets up credential storage before asking for a token", {
  withr::local_options(easygit.interactive = TRUE)
  order <- character()
  testthat::local_mocked_bindings(
    auth_token = function(host) NULL,
    ensure_credential_helper = function(...) order <<- c(order, "helper"),
    store_credential = function(host) order <<- c(order, "store"),
    browse_url = function(url) NULL,
    api_user = function(...) list(ok = NA, user = NA_character_)
  )
  local_answers("n")
  quiet(git.auth("github.com"))
  expect_equal(order, c("helper", "store"))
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
