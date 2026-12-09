# The small pieces of sign-in that the walkthrough tests do not reach: the thin
# wrappers around gitcreds and gert, host picking, and the status checklist.

test_that("store_token() hands the token to Git's credential helper without prompting", {
  rec <- new.env()
  testthat::local_mocked_bindings(
    gitcreds_approve = function(creds) {
      rec$creds <- creds
      rec$gcm <- Sys.getenv("GCM_INTERACTIVE")
    },
    .package = "gitcreds"
  )
  expect_true(store_token("git.example.com", "me", "secret"))
  expect_equal(
    rec$creds,
    list(
      protocol = "https",
      host = "git.example.com",
      username = "me",
      password = "secret"
    )
  )
  expect_equal(rec$gcm, "never")
})

test_that("store, remove and read credential wrappers use the https address", {
  rec <- new.env()
  testthat::local_mocked_bindings(
    gitcreds_set = function(url) {
      rec$set <- url
    },
    gitcreds_delete = function(url) {
      rec$delete <- url
    },
    gitcreds_get = function(url, use_cache, set_cache) {
      rec$get <- list(url = url, use_cache = use_cache, set_cache = set_cache)
      list(username = "me", password = "tok")
    },
    .package = "gitcreds"
  )
  expect_true(store_credential("git.example.com"))
  expect_true(remove_credential("git.example.com"))
  expect_equal(stored_credential("git.example.com")$password, "tok")
  expect_equal(rec$set, "https://git.example.com")
  expect_equal(rec$delete, "https://git.example.com")
  expect_equal(rec$get$url, "https://git.example.com")
  expect_false(rec$get$use_cache)
  expect_false(rec$get$set_cache)
})

test_that("stored_credential() is NULL when nothing is stored", {
  testthat::local_mocked_bindings(
    gitcreds_get = function(...) stop("no credentials"),
    .package = "gitcreds"
  )
  expect_null(stored_credential("git.example.com"))
})

test_that("set_credential_helper() writes Git's global setting and returns it", {
  rec <- new.env()
  testthat::local_mocked_bindings(
    git_config_global_set = function(name, value) {
      rec$name <- name
      rec$value <- value
    },
    .package = "gert"
  )
  expect_equal(
    set_credential_helper("cache --timeout=28800"),
    "cache --timeout=28800"
  )
  expect_equal(rec$name, "credential.helper")
  expect_equal(rec$value, "cache --timeout=28800")
})

test_that("identity_configured() reads the project's setting, or the global one outside a project", {
  repo <- local_repo()
  withr::local_dir(repo)
  expect_equal(
    identity_configured(),
    isTRUE(gert::user_is_configured(repo = repo))
  )

  elsewhere <- withr::local_tempdir()
  withr::local_dir(elsewhere)
  testthat::local_mocked_bindings(
    git_config_global = function() {
      tibble::tibble(name = c("user.name", "user.email"), value = c("a", "b"))
    },
    .package = "gert"
  )
  expect_true(identity_configured())
  testthat::local_mocked_bindings(
    git_config_global = function() {
      tibble::tibble(name = "user.name", value = "a")
    },
    .package = "gert"
  )
  expect_false(identity_configured())
  testthat::local_mocked_bindings(
    git_config_global = function() stop("no global config"),
    .package = "gert"
  )
  expect_false(identity_configured())
})

test_that("a token that cannot be stored aborts with the reason", {
  testthat::local_mocked_bindings(
    ensure_credential_helper = function(...) invisible(),
    store_token = function(...) stop("helper exploded")
  )
  expect_error(
    save_token("git.example.com", "gitlab", "tok", "me", "git"),
    "helper exploded"
  )
})

test_that("a credential that cannot be removed aborts with the reason", {
  withr::local_envvar(GITLAB_PAT = "", GITLAB_TOKEN = "")
  testthat::local_mocked_bindings(
    stored_credential = function(host) list(username = "me", password = "tok"),
    remove_credential = function(host) stop("store is locked")
  )
  expect_error(
    quiet(git.auth_remove("gitlab.com", confirm = FALSE)),
    "store is locked"
  )
})

test_that("a server is picked from the ones you are signed in to", {
  withr::local_envvar(
    GITHUB_PAT = "",
    GITHUB_TOKEN = "",
    GH_TOKEN = "",
    GITLAB_PAT = "",
    GITLAB_TOKEN = ""
  )
  testthat::local_mocked_bindings(repo_hosts = function() character())
  withr::local_options(easygit.hosts = NULL, easygit.providers = NULL)

  testthat::local_mocked_bindings(auth_token = function(host) NULL)
  expect_error(
    pick_auth_host(only_signed_in = TRUE),
    "not signed in to any server"
  )

  testthat::local_mocked_bindings(
    auth_token = function(host) {
      if (host == "gitlab.com") list(token = "x", source = "test") else NULL
    }
  )
  expect_equal(pick_auth_host(only_signed_in = TRUE), "gitlab.com")
})

test_that("a menu choice, or a typed server name, picks the server", {
  testthat::local_mocked_bindings(repo_hosts = function() character())
  withr::local_options(easygit.hosts = NULL, easygit.providers = NULL)

  local_answers("1")
  expect_equal(quiet_out(quiet(pick_auth_host())), "github.com")

  local_answers("3", "https://Git.Example.com/")
  expect_equal(quiet_out(quiet(pick_auth_host())), "git.example.com")
})

test_that("choosing another server and typing nothing cancels", {
  testthat::local_mocked_bindings(repo_hosts = function() character())
  withr::local_options(easygit.hosts = NULL, easygit.providers = NULL)
  local_answers("3", "")
  expect_error(quiet_out(quiet(pick_auth_host())))
})

test_that("repo_hosts() is empty outside a repository and for one with no remote", {
  withr::local_dir(withr::local_tempdir())
  expect_equal(repo_hosts(), character())

  repo <- local_repo()
  withr::local_dir(repo)
  expect_equal(repo_hosts(), character())

  gert::git_remote_add(
    "https://git.example.com/lab/p.git",
    "origin",
    repo = repo
  )
  expect_equal(repo_hosts(), "git.example.com")
})

test_that("providers without an API still get a variable name and a scope sentence", {
  expect_equal(token_env_vars("other"), "GIT_TOKEN")
  expect_match(token_scopes("other"), "read and write")
})

test_that("browse_url() hands the address to the system browser", {
  rec <- new.env()
  testthat::local_mocked_bindings(
    browseURL = function(url, ...) {
      rec$url <- url
    },
    .package = "utils"
  )
  browse_url("https://example.com/")
  expect_equal(rec$url, "https://example.com/")
})

test_that("has_token_already() names the server in its question", {
  rec <- new.env()
  testthat::local_mocked_bindings(
    ask_yes_no = function(prompt) {
      rec$prompt <- prompt
      TRUE
    }
  )
  expect_true(has_token_already("git.example.com"))
  expect_match(rec$prompt, "git.example.com", fixed = TRUE)
})

test_that("gh_cli_token() reads the GitHub CLI's answer and ignores failures", {
  testthat::local_mocked_bindings(
    Sys.which = function(names) c(gh = "gh"),
    .package = "base"
  )
  run_with <- function(res) {
    testthat::local_mocked_bindings(
      run = function(...) res,
      .package = "processx"
    )
    gh_cli_token("github.com")
  }
  expect_equal(run_with(list(status = 0L, stdout = "ghp_abc\n")), "ghp_abc")
  expect_null(run_with(list(status = 1L, stdout = "")))
  expect_null(run_with(list(status = 0L, stdout = "\n")))
  testthat::local_mocked_bindings(
    run = function(...) stop("gh crashed"),
    .package = "processx"
  )
  expect_null(gh_cli_token("github.com"))
})

test_that("gh_cli_token() is NULL when the GitHub CLI is not installed", {
  testthat::local_mocked_bindings(
    Sys.which = function(names) c(gh = ""),
    .package = "base"
  )
  expect_null(gh_cli_token("github.com"))
})

test_that("SSH keys are read from the .ssh folder, and none is fine", {
  home <- withr::local_tempdir()
  testthat::local_mocked_bindings(ssh_dir = function() file.path(home, ".ssh"))
  expect_equal(ssh_public_keys(), character())
  dir.create(file.path(home, ".ssh"))
  writeLines("ssh-ed25519 AAAA", file.path(home, ".ssh", "id_ed25519.pub"))
  writeLines("private", file.path(home, ".ssh", "id_ed25519"))
  expect_equal(basename(ssh_public_keys()), "id_ed25519.pub")
})

test_that("ssh_dir() is the .ssh folder in the home directory", {
  expect_equal(basename(ssh_dir()), ".ssh")
  expect_equal(
    normalizePath(dirname(ssh_dir()), winslash = "/"),
    normalizePath(path.expand("~"), winslash = "/")
  )
})

test_that("current_credential_helper() lists each helper, and is empty if Git fails", {
  testthat::local_mocked_bindings(
    git_cli = function(...) list(stdout = "manager\ncache --timeout=3600\n")
  )
  expect_equal(
    current_credential_helper(),
    c("manager", "cache --timeout=3600")
  )
  testthat::local_mocked_bindings(git_cli = function(...) stop("no git"))
  expect_equal(current_credential_helper(), character())
})

test_that("git.auth_check() says when it did not test the token, and when it could not", {
  mock_auth_world()
  skipped <- quiet(git.auth_check("github.com", check = FALSE))
  expect_equal(skipped$detail[skipped$id == "valid"], "not checked")

  mock_auth_world(
    api_user = function(host, provider, token) {
      list(ok = NA, user = NA, scopes = NULL)
    }
  )
  offline <- quiet(git.auth_check("github.com"))
  expect_match(offline$detail[offline$id == "valid"], "could not reach")
})

test_that("git.auth_check() names the SSH key it found", {
  mock_auth_world(ssh_public_keys = function() "/home/me/.ssh/id_ed25519.pub")
  chk <- quiet(git.auth_check("github.com"))
  expect_equal(chk$detail[chk$id == "ssh"], "id_ed25519.pub")
  expect_true(chk$ok[chk$id == "ssh"])
})

test_that("a failed optional check is drawn as a warning, a required one as a failure", {
  mock_auth_world()
  chk <- quiet(git.auth_check("github.com"))
  chk$ok[chk$id == "ssh"] <- FALSE
  chk$ok[chk$id == "git"] <- FALSE
  out <- paste(capture.output(print(chk)), collapse = "\n")
  ssh <- grep("SSH key", strsplit(out, "\n", fixed = TRUE)[[1]], value = TRUE)
  git <- grep(
    "Git program",
    strsplit(out, "\n", fixed = TRUE)[[1]],
    value = TRUE
  )
  expect_true(grepl(cli::symbol$warning, ssh, fixed = TRUE))
  expect_true(grepl(cli::symbol$cross, git, fixed = TRUE))
})

test_that("a decline to open GitHub's token page leaves the address to copy", {
  testthat::local_mocked_bindings(
    ask_yes_no = function(prompt) FALSE
  )
  withr::local_options(easygit.use_usethis = TRUE)
  skip_if_not_installed("usethis")
  expect_match(
    all_messages(open_token_page("github.com", "github")),
    "Open this yourself"
  )
})
