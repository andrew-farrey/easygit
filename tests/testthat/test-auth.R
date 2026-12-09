test_that("hosts and providers are parsed from the many shapes URLs take", {
  expect_equal(clean_host("https://github.com/user/repo.git"), "github.com")
  expect_equal(clean_host("git@gitlab.com:user/repo.git"), "gitlab.com")
  expect_equal(
    clean_host("https://user@git.corp.example.com:8443/x"),
    "git.corp.example.com"
  )
  expect_equal(clean_host("GitHub.com"), "github.com")
  expect_true(is.na(host_from_url("")))

  expect_equal(provider_for("github.com"), "github")
  expect_equal(provider_for("github.mycompany.com"), "github")
  expect_equal(provider_for("gitlab.example.org"), "gitlab")
  expect_equal(provider_for("git.mycompany.com"), "other")
})

test_that("API endpoints and token pages follow the provider", {
  expect_equal(api_base("github.com", "github"), "https://api.github.com")
  expect_equal(
    api_base("ghe.corp.com", "github"),
    "https://ghe.corp.com/api/v3"
  )
  expect_equal(api_base("gitlab.com", "gitlab"), "https://gitlab.com/api/v4")
  expect_true(is.na(api_base("git.corp.com", "other")))
  expect_match(
    token_page("github.com", "github"),
    "^https://github.com/settings/tokens/new"
  )
  expect_match(token_page("gitlab.com", "gitlab"), "personal_access_tokens")
  expect_true(is.na(token_page("git.corp.com", "other")))
})

test_that("auth_token() prefers environment variables, then the credential store", {
  withr::local_envvar(GITHUB_PAT = "", GITHUB_TOKEN = "", GH_TOKEN = "")
  testthat::local_mocked_bindings(stored_credential = function(host) NULL)
  expect_null(auth_token("github.com"))

  testthat::local_mocked_bindings(
    stored_credential = function(host) {
      list(username = "me", password = "stored-secret")
    }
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

  httr2::local_mocked_responses(list(reply(
    401,
    list(message = "Bad credentials")
  )))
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
      if (host == "github.com") {
        list(token = secret, source = "Git credential manager")
      } else {
        NULL
      }
    },
    api_user = function(host, provider, token) {
      list(ok = TRUE, user = "octocat")
    },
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
    auth_token = function(host) {
      list(token = "t", source = "environment variable GITHUB_PAT")
    },
    repo_hosts = function() character(),
    ssh_public_keys = function() "~/.ssh/id_ed25519.pub"
  )
  testthat::local_mocked_bindings(api_user = function(...) {
    list(ok = FALSE, user = NA_character_)
  })
  printed <- paste(
    capture.output(print(git.auth_status("github.com"))),
    collapse = "\n"
  )
  expect_match(printed, "rejected")
  expect_match(printed, "SSH key exists")

  testthat::local_mocked_bindings(api_user = function(...) {
    list(ok = NA, user = NA_character_)
  })
  expect_match(
    paste(capture.output(print(git.auth_status("github.com"))), collapse = ""),
    "not verified"
  )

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
  testthat::local_mocked_bindings(current_credential_helper = function() {
    "manager"
  })
  dir <- withr::local_tempdir()
  pub <- file.path(dir, "id_ed25519.pub")
  writeLines("ssh-ed25519 AAAAPUBLICKEY comment", pub)
  testthat::local_mocked_bindings(
    ssh_public_keys = function() pub,
    browse_url = function(url) NULL
  )
  local_answers("n", "n", "n")
  out <- capture.output({
    msgs <- all_messages(git.auth("github.com", method = "ssh"))
  })
  expect_true(any(grepl("AAAAPUBLICKEY", out)))
  expect_match(msgs, "settings/ssh/new")

  testthat::local_mocked_bindings(ssh_public_keys = function() character())
  msgs <- all_messages(git.auth("github.com", method = "ssh"))
  expect_match(msgs, "No SSH key")
})

test_that("git.auth_remove() removes stored credentials but not environment ones", {
  rec <- new.env()
  rec$removed <- NULL
  testthat::local_mocked_bindings(
    auth_token = function(host) {
      list(token = "t", source = "Git credential manager")
    },
    remove_credential = function(host) {
      rec$removed <- host
      invisible(TRUE)
    }
  )
  withr::local_options(easygit.interactive = FALSE)
  expect_error(git.auth_remove("github.com"), "needs a human")
  expect_null(rec$removed)

  local_answers("y")
  quiet(git.auth_remove("github.com"))
  expect_equal(rec$removed, "github.com")

  testthat::local_mocked_bindings(
    auth_token = function(host) {
      list(token = "t", source = "environment variable GITHUB_PAT")
    }
  )
  expect_error(
    git.auth_remove("github.com", confirm = FALSE),
    "environment variable"
  )

  testthat::local_mocked_bindings(auth_token = function(host) NULL)
  expect_match(all_messages(git.auth_remove("github.com")), "Nothing to remove")
})

test_that("a missing credential store is detected and set up on request", {
  rec <- new.env()
  rec$set_to <- NULL
  rec$helper <- character()
  testthat::local_mocked_bindings(
    current_credential_helper = function() rec$helper,
    set_credential_helper = function(value) {
      rec$set_to <- value
      rec$helper <- value
      invisible(value)
    }
  )

  # Something already configured: nothing to do, nothing asked
  rec$helper <- "manager"
  expect_equal(ensure_credential_helper(windows = FALSE), "manager")
  expect_null(rec$set_to)

  # Nothing configured, unattended: refuse rather than guess
  rec$helper <- character()
  withr::local_options(easygit.interactive = FALSE)
  expect_error(
    quiet(ensure_credential_helper(windows = FALSE)),
    "Name one explicitly"
  )

  # Memory cache (option 1)
  local_answers("1")
  quiet(ensure_credential_helper(windows = FALSE))
  expect_equal(rec$set_to, "cache --timeout=28800")

  # Plain-text file (option 2) needs a second, explicit yes
  rec$helper <- character()
  rec$set_to <- NULL
  local_answers("2", "n")
  expect_error(quiet(ensure_credential_helper(windows = FALSE)), "Canceled")
  expect_null(rec$set_to)
  local_answers("2", "y")
  msgs <- all_messages(ensure_credential_helper(windows = FALSE))
  expect_equal(rec$set_to, "store")
  expect_match(msgs, "git-credentials")

  # Neither (option 3): explain the alternatives and change nothing
  rec$helper <- character()
  rec$set_to <- NULL
  local_answers("3")
  expect_error(
    quiet(ensure_credential_helper(windows = FALSE)),
    "keep = \"renviron\"",
    fixed = TRUE
  )
  expect_null(rec$set_to)
})

test_that("on Windows a missing credential manager points at the Git installer", {
  testthat::local_mocked_bindings(current_credential_helper = function() {
    character()
  })
  expect_error(
    quiet(ensure_credential_helper(windows = TRUE)),
    "Credential Manager"
  )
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

  testthat::local_mocked_bindings(current_credential_helper = function() {
    "cache --timeout=28800"
  })
  out <- paste(capture.output(print(git.auth_status())), collapse = "\n")
  expect_match(out, "Credential storage: cache")
})

test_that("current_credential_helper() reads Git's configuration", {
  helpers <- current_credential_helper()
  expect_type(helpers, "character")
})

# The guided sign-in ----------------------------------------------------------

test_that("git.auth_check() is a read-only checklist", {
  mock_auth_world()
  chk <- git.auth_check("github.com")
  expect_s3_class(chk, "tbl_df")
  expect_equal(
    chk$id,
    c(
      "git",
      "identity",
      "storage",
      "token",
      "valid",
      "scopes",
      "gitstore",
      "ssh"
    )
  )
  expect_true(all(chk$ok[chk$required]))
  out <- paste(capture.output(print(chk)), collapse = "\n")
  expect_match(out, "signed in as octocat")
  expect_false(grepl("tok-secret", out, fixed = TRUE))
  expect_false(any(grepl("tok-secret", unlist(chk), fixed = TRUE)))
})

test_that("git.auth_check() says so when it falls back to github.com", {
  mock_auth_world(repo_hosts = function() character())
  msgs <- all_messages(git.auth_check())
  expect_match(msgs, "no single remote")
  expect_match(msgs, "github.com")
  # With a single remote, no such note is needed
  mock_auth_world(repo_hosts = function() "gitlab.example.com")
  chk <- quiet(git.auth_check())
  expect_equal(attr(chk, "host"), "gitlab.example.com")
  expect_false(grepl("no single remote", all_messages(git.auth_check())))
})

test_that("git.auth_check() explains each thing that is missing", {
  mock_auth_world(
    git_available = function() FALSE,
    identity_configured = function() FALSE,
    current_credential_helper = function() character(),
    auth_token = function(host) NULL
  )
  chk <- git.auth_check("gitlab.com")
  expect_equal(
    chk$ok[chk$id %in% c("git", "identity", "storage", "token")],
    rep(FALSE, 4)
  )
  expect_true(all(is.na(chk$ok[chk$id %in% c("valid", "scopes")])))
  out <- paste(capture.output(print(chk)), collapse = "\n")
  expect_match(out, "git-scm.com")
  expect_match(out, "git.auth(\"gitlab.com\")", fixed = TRUE)
})

test_that("credential storage is required even when the token comes from an environment variable", {
  mock_auth_world(
    current_credential_helper = function() character(),
    auth_token = function(host) {
      list(token = "t", source = "environment variable GITLAB_PAT")
    }
  )
  chk <- git.auth_check("gitlab.com")
  expect_true(chk$required[chk$id == "storage"])
  expect_false(chk$ok[chk$id == "storage"])
})

env_only_token <- function(host) {
  list(
    token = paste0("env-secret-", strrep("e", 30)),
    source = "environment variable GITHUB_PAT_GITHUB_EXAMPLE_EDU"
  )
}

test_that("git.auth_check() notices a token that only push-and-pull cannot find", {
  mock_auth_world(
    auth_token = env_only_token,
    stored_credential = function(host) NULL
  )
  chk <- git.auth_check("github.example.edu")
  row <- chk[chk$id == "gitstore", ]
  expect_false(row$ok)
  expect_true(row$required)
  expect_match(row$detail, "push, pull and clone")
  expect_match(row$fix, "git.auth(\"github.example.edu\")", fixed = TRUE)

  # Once Git's store holds it too, the check passes
  mock_auth_world(
    auth_token = env_only_token,
    stored_credential = function(host) list(password = "x")
  )
  chk <- git.auth_check("github.example.edu")
  expect_true(chk$ok[chk$id == "gitstore"])

  # A token that came from Git's own store is, by definition, there
  mock_auth_world()
  chk <- git.auth_check("github.com")
  expect_true(chk$ok[chk$id == "gitstore"])
})

test_that("with no credential store at all, the Git-store check fails too", {
  mock_auth_world(
    auth_token = env_only_token,
    current_credential_helper = function() character()
  )
  row <- git.auth_check("github.example.edu")
  row <- row[row$id == "gitstore", ]
  expect_false(row$ok)
  expect_true(row$required)
})

test_that("no token means nothing to put in Git's store yet", {
  mock_auth_world(auth_token = function(host) NULL)
  row <- git.auth_check("github.example.edu")
  row <- row[row$id == "gitstore", ]
  expect_true(is.na(row$ok))
  expect_false(row$required)
})

test_that("git.auth() copies an environment-only token into Git's store when allowed", {
  rec <- new.env()
  rec$saved <- NULL
  mock_auth_world(
    auth_token = env_only_token,
    stored_credential = function(host) NULL,
    store_token = function(host, user, token) {
      rec$saved <- list(host, user, token)
    }
  )
  local_answers("y")
  out <- capture.output({
    msgs <- all_messages(git.auth("github.example.edu"))
  })
  expect_equal(rec$saved[[1]], "github.example.edu")
  expect_equal(rec$saved[[2]], "octocat")
  expect_equal(rec$saved[[3]], env_only_token("x")$token)
  expect_match(msgs, "Saved in Git's credential store")
  expect_false(grepl(
    rec$saved[[3]],
    paste(c(out, msgs), collapse = ""),
    fixed = TRUE
  ))
})

test_that("git.auth() leaves Git's store alone when the copy is declined", {
  rec <- new.env()
  rec$saved <- FALSE
  mock_auth_world(
    auth_token = env_only_token,
    stored_credential = function(host) NULL,
    store_token = function(host, user, token) {
      rec$saved <- TRUE
    }
  )
  local_answers("n")
  msgs <- all_messages(capture.output(git.auth("github.example.edu")))
  expect_false(rec$saved)
  expect_match(msgs, "Left as it is")
})

test_that("a new token goes where it is needed without a question", {
  rep_with <- function(source) {
    data.frame(id = "token", detail = source)
  }
  # A credential store exists: use it, no menu
  testthat::local_mocked_bindings(
    current_credential_helper = function() "manager"
  )
  expect_equal(quiet(default_keep(rep_with("none found"))), "git")
  # The old token lives in .Renviron: refresh it there and fill Git's store too
  expect_equal(
    quiet(default_keep(rep_with("environment variable GITLAB_PAT_X"))),
    "both"
  )
  # No store at all: the choice is real, so ask
  testthat::local_mocked_bindings(
    current_credential_helper = function() character()
  )
  expect_equal(quiet(default_keep(rep_with("none found"))), "ask")
})

test_that("pushing, fetching and cloning never open a sign-in window", {
  rec <- new.env()
  rec$seen <- list()
  record <- function(...) {
    rec$seen[[length(rec$seen) + 1]] <- c(
      Sys.getenv("GCM_INTERACTIVE"),
      Sys.getenv("GIT_TERMINAL_PROMPT")
    )
    invisible()
  }
  testthat::local_mocked_bindings(
    git_push = record,
    git_fetch = record,
    git_clone = record,
    .package = "gert"
  )
  withr::local_envvar(GCM_INTERACTIVE = NA, GIT_TERMINAL_PROMPT = NA)
  gert_push(remote = "origin")
  gert_fetch(remote = "origin")
  gert_clone(url = "https://example.com/a.git", path = tempfile())
  expect_length(rec$seen, 3)
  expect_true(all(vapply(rec$seen, identical, logical(1), c("never", "0"))))
  # and the caller's own environment is put back afterwards
  expect_equal(Sys.getenv("GCM_INTERACTIVE", "<unset>"), "<unset>")
})

test_that("git.auth() stops at once when everything already works", {
  rec <- new.env()
  rec$stored <- FALSE
  mock_auth_world(store_credential = function(host) {
    rec$stored <- TRUE
  })
  local_answers(NA_character_) # any question would fail the test
  out <- capture.output({
    msgs <- all_messages({
      res <- git.auth("github.com")
    })
  })
  expect_equal(res, "github.com")
  expect_match(msgs, "all set", ignore.case = TRUE)
  expect_false(rec$stored)
  expect_match(paste(out, collapse = ""), "signed in as octocat")
})

test_that("git.auth() creates a token when there is none, then checks again", {
  calls <- new.env()
  mock_auth_world(
    auth_token = token_after_first_ask(),
    open_token_page = function(host, provider) {
      calls$opened <- host
    },
    store_credential = function(host) {
      calls$stored <- host
    }
  )
  out <- capture.output({
    msgs <- all_messages(git.auth("github.com"))
  })
  expect_equal(calls$opened, "github.com")
  expect_equal(calls$stored, "github.com")
  all_out <- paste(c(out, msgs), collapse = "\n")
  expect_match(all_out, "none found")
  expect_match(all_out, "All set")
  expect_false(grepl("new-secret", all_out, fixed = TRUE))
})

test_that("git.auth() offers to reuse the GitHub CLI sign-in instead of a new token", {
  rec <- new.env()
  rec$saved <- NULL
  mock_auth_world(
    auth_token = token_after_first_ask(),
    gh_cli_token = function(host) "gh-secret",
    store_token = function(host, user, token) {
      rec$saved <- list(host = host, user = user, token = token)
    },
    store_credential = function(host) stop("should not ask for a new token"),
    open_token_page = function(host, provider) {
      stop("should not open the browser")
    }
  )
  local_answers("y")
  out <- capture.output({
    msgs <- all_messages(git.auth("github.com"))
  })
  expect_equal(rec$saved$host, "github.com")
  expect_equal(rec$saved$user, "octocat")
  expect_equal(rec$saved$token, "gh-secret")
  all_out <- paste(c(out, msgs), collapse = "\n")
  expect_match(all_out, "GitHub CLI")
  expect_false(grepl("gh-secret", all_out, fixed = TRUE))
})

test_that("declining the GitHub CLI sign-in falls back to a new token", {
  rec <- new.env()
  rec$opened <- FALSE
  rec$stored <- FALSE
  mock_auth_world(
    auth_token = token_after_first_ask(),
    gh_cli_token = function(host) "gh-secret",
    open_token_page = function(host, provider) {
      rec$opened <- TRUE
    },
    store_credential = function(host) {
      rec$stored <- TRUE
    },
    store_token = function(...) stop("must not copy the gh token after a no")
  )
  local_answers("n")
  quiet(capture.output(git.auth("github.com")))
  expect_true(rec$opened)
  expect_true(rec$stored)
})

test_that("the GitHub CLI sign-in is not offered when it lacks the needed permissions", {
  rec <- new.env()
  rec$stored <- FALSE
  mock_auth_world(
    auth_token = token_after_first_ask(),
    gh_cli_token = function(host) "gh-weak",
    api_user = function(host, provider, token) {
      list(ok = TRUE, user = "octocat", scopes = "gist")
    },
    store_token = function(...) {
      stop("a token without repo access must not be copied")
    },
    store_credential = function(host) {
      rec$stored <- TRUE
    }
  )
  quiet(capture.output(git.auth("github.com")))
  expect_true(rec$stored)
})

test_that("git.auth() replaces a token the server rejects", {
  rec <- new.env()
  rec$stored <- FALSE
  rec$removed <- NULL
  rec$asked <- 0L
  mock_auth_world(
    # rejected when first checked, accepted once the new token is saved
    api_user = function(host, provider, token) {
      rec$asked <- rec$asked + 1L
      list(
        ok = rec$asked > 1L,
        user = "tanuki",
        scopes = c("api", "write_repository")
      )
    },
    store_credential = function(host) {
      rec$stored <- TRUE
    },
    remove_credential = function(host) {
      rec$removed <- host
    }
  )
  out <- capture.output({
    msgs <- all_messages(git.auth("gitlab.com"))
  })
  all_out <- paste(
    c(out, msgs),
    collapse = "
"
  )
  expect_true(rec$stored)
  expect_equal(rec$removed, "gitlab.com") # the stale one is cleared first
  expect_match(all_out, "rejected")
  expect_match(all_out, "accepted it")
})

test_that("git.auth() asks for a new token when permissions are missing", {
  rec <- new.env()
  rec$stored <- FALSE
  rec$asked <- 0L
  mock_auth_world(
    api_user = function(host, provider, token) {
      rec$asked <- rec$asked + 1L
      list(
        ok = TRUE,
        user = "octocat",
        scopes = if (rec$asked == 1L) {
          c("gist", "read:org")
        } else {
          c("repo", "workflow")
        }
      )
    },
    store_credential = function(host) {
      rec$stored <- TRUE
    }
  )
  out <- capture.output({
    msgs <- all_messages(git.auth("github.com"))
  })
  all_out <- paste(
    c(out, msgs),
    collapse = "
"
  )
  expect_match(all_out, "missing: repo")
  expect_match(all_out, "lacks permissions")
  expect_true(rec$stored)
})

test_that("git.auth() collects name and email when Git has none", {
  rec <- new.env()
  rec$set <- NULL
  rec$configured <- FALSE
  mock_auth_world(
    identity_configured = function() rec$configured,
    git.identity = function(name, email, ...) {
      rec$set <- c(name, email)
      rec$configured <- TRUE
    }
  )
  local_answers("Ada Lovelace", "ada@example.com")
  quiet(capture.output(git.auth("github.com")))
  expect_equal(rec$set, c("Ada Lovelace", "ada@example.com"))

  rec$configured <- FALSE
  rec$set <- NULL
  local_answers("Ada", "not-an-email")
  expect_error(quiet(capture.output(git.auth("github.com"))), "both needed")
  expect_null(rec$set)
})

test_that("git.auth() sets up credential storage before it asks for a token", {
  rec <- new.env()
  rec$order <- character()
  rec$helper <- character()
  mock_auth_world(
    auth_token = token_after_first_ask(),
    current_credential_helper = function() rec$helper,
    ensure_credential_helper = function(...) {
      if (length(rec$helper) == 0) {
        # a no-op once storage exists, as in the real function
        rec$order <- c(rec$order, "helper")
        rec$helper <- "cache"
      }
    },
    store_credential = function(host) {
      rec$order <- c(rec$order, "store")
    }
  )
  quiet(capture.output(git.auth("github.com")))
  expect_equal(rec$order, c("helper", "store"))
})

test_that("git.auth() reports a storage failure with guidance", {
  mock_auth_world(
    auth_token = function(host) NULL,
    store_credential = function(host) stop("no helper")
  )
  expect_error(
    quiet(capture.output(git.auth("github.com"))),
    "credential helper"
  )
})

test_that("git.auth() cannot fix a missing Git program", {
  mock_auth_world(git_available = function() FALSE)
  expect_error(quiet(capture.output(git.auth("github.com"))), "git-scm.com")
})

test_that("scope_status() judges permissions per provider", {
  expect_true(scope_status("github", c("repo", "workflow"))$ok)
  expect_match(
    scope_status("github", "repo")$detail,
    "workflow to start workflows"
  )
  expect_false(scope_status("github", c("gist", "read:org"))$ok)
  expect_false(scope_status("github", character(0))$ok) # a token with no scopes at all
  expect_true(is.na(scope_status("github", NA_character_)$ok)) # fine-grained: cannot tell
  expect_true(scope_status("gitlab", c("api", "write_repository"))$ok)
  expect_match(scope_status("gitlab", "api")$detail, "write_repository to push")
  expect_false(scope_status("gitlab", "read_api")$ok)
  expect_true(is.na(scope_status("other", "x")$ok))
})

test_that("api_user() reads token scopes from GitHub's header and GitLab's endpoint", {
  gh <- httr2::response(
    status_code = 200,
    headers = list(
      `Content-Type` = "application/json",
      `X-OAuth-Scopes` = "repo, workflow"
    ),
    body = charToRaw('{"login":"octocat"}')
  )
  mock_api(list("GET /user" = gh))
  expect_equal(
    api_user("github.com", "github", "t")$scopes,
    c("repo", "workflow")
  )

  # Fine-grained tokens send no header: unknown, not "no permissions"
  mock_api(list("GET /user" = json(list(login = "octocat"))))
  expect_true(is.na(api_user("github.com", "github", "t")$scopes))

  mock_api(list(
    "GET /personal_access_tokens/self" = json(list(
      scopes = list("api", "read_repository")
    )),
    "GET /user" = json(list(username = "tanuki"))
  ))
  res <- api_user("gitlab.com", "gitlab", "t")
  expect_equal(res$user, "tanuki")
  expect_equal(res$scopes, c("api", "read_repository"))

  # An older GitLab without that endpoint
  mock_api(list(
    "GET /personal_access_tokens/self" = json(
      list(message = "404"),
      status = 404
    ),
    "GET /user" = json(list(username = "tanuki"))
  ))
  expect_true(is.na(api_user("gitlab.com", "gitlab", "t")$scopes))
})

test_that("open_token_page() uses usethis for github.com and the server's page otherwise", {
  rec <- new.env()
  withr::local_options(easygit.interactive = TRUE, easygit.use_usethis = FALSE)
  rec$opened <- NULL
  testthat::local_mocked_bindings(browse_url = function(url) {
    rec$opened <- url
  })
  local_answers("y")
  quiet(open_token_page("github.com", "github"))
  expect_match(rec$opened, "github.com/settings/tokens/new")

  local_answers("y")
  quiet(open_token_page("git.corp.com", "gitlab"))
  expect_match(
    rec$opened,
    "git.corp.com/-/user_settings/personal_access_tokens"
  )

  local_answers("n")
  msgs <- all_messages(open_token_page("git.corp.com", "gitlab"))
  expect_match(msgs, "Open this address in your browser")
  msgs <- all_messages(open_token_page("git.corp.com", "other"))
  expect_match(msgs, "find the token page")

  skip_if_not_installed("usethis")
  withr::local_options(easygit.use_usethis = TRUE)
  rec$used <- NULL
  testthat::local_mocked_bindings(
    create_github_token = function(scopes, description, ...) {
      rec$used <- scopes
    },
    .package = "usethis"
  )
  local_answers("y")
  quiet(open_token_page("github.com", "github"))
  expect_true(all(c("repo", "workflow") %in% rec$used))
})

test_that("gh_cli_token() returns a token string or NULL, never an error", {
  tok <- gh_cli_token("no-such-host.invalid")
  expect_true(is.null(tok) || (is.character(tok) && length(tok) == 1))
})

test_that("git.auth() with no host uses the project's server, or offers a menu", {
  rec <- new.env()
  rec$stored <- NULL
  mock_auth_world(
    auth_token = token_after_first_ask(),
    store_credential = function(host) {
      rec$stored <- host
    },
    repo_hosts = function() "gitlab.example.com"
  )
  msgs <- all_messages(capture.output(git.auth()))
  expect_equal(rec$stored, "gitlab.example.com")
  expect_match(msgs, "server of this project")

  # No project: pick from the list (github.com is #1)
  rec$stored <- NULL
  mock_auth_world(
    auth_token = token_after_first_ask(),
    store_credential = function(host) {
      rec$stored <- host
    }
  )
  local_answers("1")
  quiet(capture.output(git.auth()))
  expect_equal(rec$stored, "github.com")
})

# The token walkthrough --------------------------------------------------------

test_that("each server gets four steps that name its exact buttons and scopes", {
  gl <- token_steps("git.corp.com", "gitlab")
  expect_length(gl, 4)
  expect_equal(
    vapply(gl, `[[`, "", "title"),
    c(
      "Open the token page",
      "Fill in the form",
      "Copy the token",
      "Paste it into R"
    )
  )
  gl_text <- paste(unlist(lapply(gl, `[[`, "lines")), collapse = "\n")
  expect_match(gl_text, "Add new token")
  expect_match(gl_text, "Create personal access token")
  expect_match(gl_text, "glpat-")
  expect_match(gl_text, "Page not found") # the fallback when GitLab's layout differs
  expect_match(gl_text, "api")
  expect_match(gl_text, "write_repository")
  expect_match(gl_text, "only once")
  expect_true(gl[[1]]$open) # the browser opens at step 1

  gh_text <- paste(
    unlist(lapply(token_steps("github.com", "github"), `[[`, "lines")),
    collapse = "\n"
  )
  expect_match(gh_text, "Generate token")
  expect_match(gh_text, "ghp_")
  expect_match(gh_text, "repo")
  expect_match(gh_text, "workflow")
  expect_match(gh_text, "single sign-on")

  other <- token_steps("git.corp.com", "other")
  expect_length(other, 4)
  expect_match(
    paste(unlist(lapply(other, `[[`, "lines")), collapse = " "),
    "does not know this server"
  )
})

test_that("every step's markup renders without errors", {
  for (prov in c("gitlab", "github", "other")) {
    host <- "git.corp.com"
    for (step in token_steps(host, prov)) {
      expect_no_error(cli::format_inline(paste(step$lines, collapse = " ")))
    }
  }
})

test_that("the walkthrough shows numbered steps in order and rec$pauses between them", {
  rec <- new.env()
  rec$pauses <- 0L
  rec$opened <- NULL
  rec$stored <- 0L
  mock_auth_world(
    pause_step = function() {
      rec$pauses <- rec$pauses + 1L
    },
    open_token_page = function(host, provider) {
      rec$opened <- c(rec$opened, host)
    },
    store_credential = function(host) {
      rec$stored <- rec$stored + 1L
    },
    auth_token = function(host) {
      list(token = strrep("a", 40), source = "Git credential manager")
    }
  )
  msgs <- all_messages(token_walkthrough(
    "git.corp.com",
    "gitlab",
    check = FALSE
  ))
  positions <- vapply(
    sprintf("Step %d of 4", 1:4),
    function(x) regexpr(x, msgs, fixed = TRUE)[1],
    numeric(1)
  )
  expect_true(all(positions > 0))
  expect_equal(order(positions), 1:4)
  expect_equal(rec$pauses, 3L) # between steps, not after the last
  expect_equal(rec$opened, "git.corp.com")
  expect_equal(rec$stored, 1L)
})

test_that("pause_step() continues on Enter and stops on q", {
  local_answers("")
  expect_no_error(quiet(pause_step()))
  local_answers("q")
  expect_error(quiet(pause_step()), "Canceled")
  local_answers("Q")
  expect_error(quiet(pause_step()), "Canceled")
})

test_that("an unreachable server prompts about the VPN before anything else", {
  rec <- new.env()
  rec$stored <- FALSE
  mock_auth_world(
    host_reachable = function(host) FALSE,
    store_credential = function(host) {
      rec$stored <- TRUE
    },
    auth_token = function(host) list(token = strrep("a", 40), source = "x")
  )
  local_answers("n")
  msgs <- all_messages(expect_error(
    token_walkthrough("git.corp.com", "gitlab", check = FALSE),
    "Canceled"
  ))
  expect_match(msgs, "VPN")
  expect_false(rec$stored)

  mock_auth_world(
    host_reachable = function(host) FALSE,
    store_credential = function(host) {
      rec$stored <- TRUE
    },
    auth_token = function(host) list(token = strrep("a", 40), source = "x")
  )
  local_answers("y")
  quiet(token_walkthrough("git.corp.com", "gitlab", check = FALSE))
  expect_true(rec$stored)
})

test_that("host_reachable() counts any HTTP reply, including errors, as reachable", {
  mock_api(list("GET https://git.up.example" = json(list(), status = 404)))
  expect_true(host_reachable("git.up.example"))
  httr2::local_mocked_responses(function(req) stop("could not resolve host"))
  expect_false(host_reachable("git.down.example"))
})

test_that("common copy-and-paste slips are named", {
  good <- strrep("a", 30)
  expect_null(token_format_problem(good, "github"))
  expect_null(token_format_problem(paste0("glpat-", strrep("x", 20)), "gitlab"))
  expect_match(
    token_format_problem(paste0(good, " ", good), "github"),
    "space or line break"
  )
  expect_match(
    token_format_problem(paste0(good, "\n"), "github"),
    "space or line break"
  )
  expect_match(
    token_format_problem(
      "https://gitlab.com/-/profile/personal_access_tokens",
      "gitlab"
    ),
    "web address"
  )
  expect_match(token_format_problem("glpat-short", "gitlab"), "too short")
})

test_that("a bad paste is cleared and the person can try again", {
  rec <- new.env()
  rec$stored <- 0L
  rec$removed <- 0L
  pasted <- c("https://git.corp.com/oops", strrep("g", 30))
  mock_auth_world(
    store_credential = function(host) {
      rec$stored <- rec$stored + 1L
    },
    remove_credential = function(host) {
      rec$removed <- rec$removed + 1L
    },
    auth_token = function(host) {
      list(token = pasted[rec$stored], source = "Git credential manager")
    }
  )
  local_answers("y") # yes, try again
  out <- capture.output({
    msgs <- all_messages({
      res <- store_and_verify("git.corp.com", "gitlab", check = FALSE)
    })
  })
  all_out <- paste(c(out, msgs), collapse = "\n")
  expect_true(res)
  expect_equal(rec$stored, 2L)
  expect_equal(rec$removed, 1L) # the bad one was rec$removed, the good one kept
  expect_match(all_out, "web address")
  expect_match(all_out, "Copy the token again")
})

test_that("a token the server rejects is rec$removed, explained, and retried at most three times", {
  rec <- new.env()
  rec$stored <- 0L
  rec$removed <- 0L
  mock_auth_world(
    store_credential = function(host) {
      rec$stored <- rec$stored + 1L
    },
    remove_credential = function(host) {
      rec$removed <- rec$removed + 1L
    },
    auth_token = function(host) {
      list(token = strrep("z", 40), source = "Git credential manager")
    },
    api_user = function(host, provider, token) {
      list(ok = FALSE, user = NA_character_, scopes = NA_character_)
    }
  )
  local_answers("y", "y") # try again twice; the third failure ends it without asking
  out <- capture.output({
    msgs <- all_messages({
      res <- store_and_verify("github.com", "github")
    })
  })
  all_out <- paste(c(out, msgs), collapse = "\n")
  expect_false(res)
  expect_equal(rec$stored, 3L)
  expect_equal(rec$removed, 3L)
  expect_match(all_out, "did not accept it")
  expect_match(all_out, "Configure SSO") # GitHub-specific cause
  expect_match(all_out, "Stopping here")
})

test_that("failure advice is specific to the server", {
  gl <- all_messages(explain_token_failure("git.corp.com", "gitlab"))
  expect_match(gl, "VPN")
  expect_match(gl, "api")
  expect_false(grepl("Configure SSO", gl, fixed = TRUE))
  gh <- all_messages(explain_token_failure("github.com", "github"))
  expect_match(gh, "Configure SSO")
})

test_that("declining another try stops cleanly", {
  mock_auth_world(
    auth_token = function(host) {
      list(token = strrep("z", 40), source = "Git credential manager")
    },
    api_user = function(host, provider, token) {
      list(ok = FALSE, user = NA_character_, scopes = NA_character_)
    }
  )
  local_answers("n")
  res <- quiet(capture.output({
    r <- store_and_verify("git.corp.com", "gitlab")
  }))
  expect_false(r)
})

test_that("nothing pasted is treated as a slip, not a success", {
  mock_auth_world(auth_token = function(host) NULL)
  local_answers("n")
  msgs <- all_messages({
    r <- store_and_verify("git.corp.com", "gitlab")
  })
  expect_false(r)
  expect_match(msgs, "Nothing was saved")
})

test_that("a stale saved token is rec$removed first, but an environment variable is left alone", {
  rec <- new.env()
  rec$removed <- NULL
  mock_auth_world(
    auth_token = function(host) {
      list(token = "t", source = "Git credential manager")
    },
    remove_credential = function(host) {
      rec$removed <- host
    }
  )
  msgs <- all_messages(drop_stale_credential("git.corp.com"))
  expect_equal(rec$removed, "git.corp.com")
  expect_match(msgs, "Removed the old saved token")

  rec$removed <- NULL
  mock_auth_world(
    auth_token = function(host) {
      list(token = "t", source = "environment variable GITLAB_PAT")
    },
    remove_credential = function(host) {
      rec$removed <- host
    }
  )
  quiet(drop_stale_credential("git.corp.com"))
  expect_null(rec$removed)
})

test_that("the whole GitLab flow works end to end for a first-time user", {
  rec <- new.env()
  rec$stored <- NULL
  rec$steps_seen <- character()
  mock_auth_world(
    auth_token = token_after_first_ask(),
    store_credential = function(host) {
      rec$stored <- host
    },
    open_token_page = function(host, provider) {
      rec$steps_seen <- c(rec$steps_seen, "opened")
    },
    pause_step = function() {
      rec$steps_seen <- c(rec$steps_seen, "pause")
    },
    api_user = function(host, provider, token) {
      list(ok = TRUE, user = "tanuki", scopes = c("api", "write_repository"))
    }
  )
  # Declare the host so nothing probes the network to find out what it is
  withr::local_options(easygit.providers = c("git.corp.com" = "gitlab"))
  out <- capture.output({
    msgs <- all_messages(git.auth("git.corp.com"))
  })
  all_out <- paste(c(out, msgs), collapse = "\n")
  expect_equal(rec$stored, "git.corp.com")
  expect_equal(rec$steps_seen, c("opened", "pause", "pause", "pause"))
  expect_match(all_out, "Step 4 of 4: Paste it into R")
  expect_match(all_out, "All set")
})

# "I already have a token" ------------------------------------------------------

test_that("someone who already has a token skips the how-to-make-one steps", {
  rec <- new.env()
  rec$stored <- 0L
  rec$opened <- FALSE
  rec$paused <- 0L
  mock_auth_world(
    has_token_already = function(host) TRUE,
    open_token_page = function(host, provider) {
      rec$opened <- TRUE
    },
    pause_step = function() {
      rec$paused <- rec$paused + 1L
    },
    store_credential = function(host) {
      rec$stored <- rec$stored + 1L
    },
    auth_token = function(host) {
      list(token = strrep("a", 40), source = "Git credential manager")
    }
  )
  msgs <- all_messages(token_walkthrough(
    "cphgit.example.edu",
    "gitlab",
    check = FALSE
  ))
  expect_match(msgs, "Paste your token")
  expect_match(msgs, "Never into a chat")
  expect_match(msgs, "api") # the permission a GitLab token needs
  expect_false(grepl("Step 1 of", msgs, fixed = TRUE))
  expect_false(rec$opened) # no browser, no step-by-step pauses
  expect_equal(rec$paused, 0L)
  expect_equal(rec$stored, 1L)
})

test_that("a token you already have is still checked, and a bad paste can be retried", {
  rec <- new.env()
  rec$stored <- 0L
  pasted <- c("two words in it", strrep("g", 40))
  mock_auth_world(
    has_token_already = function(host) TRUE,
    store_credential = function(host) {
      rec$stored <- rec$stored + 1L
    },
    auth_token = function(host) {
      list(token = pasted[rec$stored], source = "Git credential manager")
    }
  )
  local_answers("y")
  out <- capture.output({
    msgs <- all_messages({
      res <- token_walkthrough("github.com", "github", check = FALSE)
    })
  })
  expect_true(res)
  expect_equal(rec$stored, 2L)
  expect_match(paste(c(out, msgs), collapse = "\n"), "space or line break")
})

test_that("git.auth() for an internal GitLab with an existing token goes straight to pasting it", {
  rec <- new.env()
  local_config()
  rec$stored <- NULL
  rec$steps_seen <- character()
  mock_auth_world(
    has_token_already = function(host) TRUE,
    auth_token = token_after_first_ask(),
    store_credential = function(host) {
      rec$stored <- host
    },
    open_token_page = function(host, provider) {
      rec$steps_seen <- c(rec$steps_seen, "opened")
    },
    api_user = function(host, provider, token) {
      list(ok = TRUE, user = "tanuki", scopes = c("api", "write_repository"))
    }
  )
  quiet(git.provider("cphgit.example.edu", "gitlab"))
  out <- capture.output({
    msgs <- all_messages(git.auth("cphgit.example.edu"))
  })
  all_out <- paste(c(out, msgs), collapse = "\n")
  expect_equal(rec$stored, "cphgit.example.edu")
  expect_length(rec$steps_seen, 0)
  expect_match(all_out, "Paste your token")
  expect_match(all_out, "All set")
})
