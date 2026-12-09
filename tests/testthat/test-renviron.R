# Keeping a token in ~/.Renviron -----------------------------------------------------
#
# Every test here uses its own temporary file. Nothing can reach the real
# ~/.Renviron: setup.R points easygit.renviron at a throwaway path for the whole
# run, and local_renviron() gives each test a fresh one.

local_renviron <- function(lines = NULL, env = parent.frame()) {
  path <- withr::local_tempfile(fileext = ".Renviron", .local_envir = env)
  if (!is.null(lines)) {
    writeLines(lines, path)
  }
  withr::local_options(easygit.renviron = path, .local_envir = env)
  path
}

test_that("the file is found the way R finds it", {
  withr::local_options(easygit.renviron = NULL)
  withr::local_envvar(R_ENVIRON_USER = "/somewhere/else/.Renviron")
  expect_equal(renviron_path(), "/somewhere/else/.Renviron")

  withr::local_envvar(R_ENVIRON_USER = NA)
  expect_equal(renviron_path(), file.path(path.expand("~"), ".Renviron"))

  withr::local_options(easygit.renviron = "/explicit/path")
  expect_equal(renviron_path(), "/explicit/path")
})

test_that("each server gets a variable named for it, and standard names keep their own", {
  expect_equal(token_env_var_name("github.com", "github"), "GITHUB_PAT")
  expect_equal(token_env_var_name("gitlab.com", "gitlab"), "GITLAB_PAT")
  expect_equal(
    token_env_var_name("git.example.edu", "gitlab"),
    "GITLAB_PAT_GIT_EXAMPLE_EDU"
  )
  expect_equal(
    token_env_var_name("ghe.corp.com", "github"),
    "GITHUB_PAT_GHE_CORP_COM"
  )
  expect_equal(
    token_env_var_name("git.corp.com", "other"),
    "GIT_PAT_GIT_CORP_COM"
  )
  expect_equal(host_slug("git-1.corp.com:8443"), "GIT_1_CORP_COM_8443")
  expect_equal(
    host_env_vars("git.example.edu"),
    c(
      "GITLAB_PAT_GIT_EXAMPLE_EDU",
      "GITHUB_PAT_GIT_EXAMPLE_EDU",
      "GIT_PAT_GIT_EXAMPLE_EDU"
    )
  )
})

test_that("a new line is appended after what is already there, with a note", {
  path <- local_renviron(c(
    "# my own settings",
    "R_LIBS_USER=~/lib",
    "EDITOR=vim"
  ))
  replaced <- renviron_set("GITLAB_PAT_X", "tok-value-123", "git.example.edu")
  expect_false(replaced)
  lines <- readLines(path)
  expect_equal(
    lines[1:3],
    c("# my own settings", "R_LIBS_USER=~/lib", "EDITOR=vim")
  ) # untouched
  expect_equal(lines[4], "")
  expect_match(
    lines[5],
    "^# easygit: sign-in token for git.example.edu, added "
  )
  expect_match(lines[5], "Permanent until you change or delete the line below")
  expect_equal(lines[6], "GITLAB_PAT_X=tok-value-123")
  expect_length(lines, 6)
})

test_that("a new file is created when there is none", {
  path <- local_renviron()
  expect_false(file.exists(path))
  renviron_set("GITHUB_PAT", "abc", "github.com")
  expect_true(file.exists(path))
  expect_equal(tail(readLines(path), 1), "GITHUB_PAT=abc")
})

test_that("saving again replaces the line in place and touches nothing else", {
  path <- local_renviron(c("A=1", "# note", "GITLAB_PAT_X=old", "B=2"))
  expect_true(renviron_set("GITLAB_PAT_X", "new"))
  expect_equal(readLines(path), c("A=1", "# note", "GITLAB_PAT_X=new", "B=2"))

  # duplicate definitions collapse to one
  writeLines(c("GITLAB_PAT_X=one", "A=1", "GITLAB_PAT_X=two"), path)
  renviron_set("GITLAB_PAT_X", "three")
  expect_equal(readLines(path), c("GITLAB_PAT_X=three", "A=1"))

  # a similarly named variable is a different variable
  writeLines(c("GITLAB_PAT_XY=keep", "GITLAB_PAT_X=old"), path)
  renviron_set("GITLAB_PAT_X", "new")
  expect_equal(readLines(path), c("GITLAB_PAT_XY=keep", "GITLAB_PAT_X=new"))
})

test_that("the file is private on systems that have permissions", {
  skip_on_os("windows")
  path <- local_renviron()
  renviron_set("GITHUB_PAT", "abc")
  expect_equal(as.character(file.mode(path)), "600")
})

test_that("only sensible variable names and one-line values are accepted", {
  local_renviron()
  expect_error(renviron_set("BAD NAME", "x"))
  expect_error(renviron_set("1BAD", "x"))
  expect_error(renviron_set("OK_NAME", "two\nlines"))
})

test_that("deleting removes the line and easygit's own note, nothing else", {
  path <- local_renviron(c(
    "A=1",
    "",
    "# easygit: sign-in token for h, added 2026-01-01. Permanent until you change or delete the line below.",
    "GITLAB_PAT_X=tok",
    "# a note of mine",
    "B=2"
  ))
  expect_true(renviron_has("GITLAB_PAT_X"))
  expect_true(renviron_unset("GITLAB_PAT_X"))
  expect_equal(readLines(path), c("A=1", "", "# a note of mine", "B=2"))
  expect_false(renviron_has("GITLAB_PAT_X"))
  expect_false(renviron_unset("GITLAB_PAT_X")) # already gone

  # a comment of the user's own above the line is theirs and stays
  writeLines(c("# mine", "GITLAB_PAT_X=tok"), path)
  renviron_unset("GITLAB_PAT_X")
  expect_equal(readLines(path), "# mine")
})

test_that("a project-level .Renviron that would hide the user-level one is detected", {
  user_file <- local_renviron()
  project <- withr::local_tempdir()
  writeLines("PROJECT=1", file.path(project, ".Renviron"))
  withr::local_dir(project)
  withr::local_envvar(R_ENVIRON_USER = NA)
  expect_match(renviron_shadowed_by(), "\\.Renviron$")

  withr::local_envvar(R_ENVIRON_USER = user_file) # R_ENVIRON_USER wins over a project file
  expect_null(renviron_shadowed_by())

  withr::local_envvar(R_ENVIRON_USER = NA)
  other <- withr::local_tempdir()
  withr::local_dir(other)
  expect_null(renviron_shadowed_by())
})

test_that("saving says plainly that it is permanent, and never shows the token", {
  path <- local_renviron()
  withr::local_envvar(GITLAB_PAT_CPHGIT_EXAMPLE_EDU = NA)
  token <- paste0("glpat-", strrep("Z", 20))

  msgs <- all_messages({
    replaced <- renviron_save(
      "GITLAB_PAT_CPHGIT_EXAMPLE_EDU",
      token,
      "cphgit.example.edu"
    )
  })
  expect_false(replaced)
  expect_match(msgs, "Saved")
  expect_match(msgs, "stays there")
  expect_match(flat(msgs), "until you overwrite it or delete the line")
  expect_match(msgs, "plain text")
  expect_match(msgs, "No restart needed")
  expect_match(msgs, "keep = \"both\"") # pushing over HTTPS needs the credential store too
  expect_false(grepl(token, msgs, fixed = TRUE))
  expect_equal(Sys.getenv("GITLAB_PAT_CPHGIT_EXAMPLE_EDU"), token) # usable immediately
  expect_true(any(grepl(token, readLines(path), fixed = TRUE)))

  msgs <- all_messages({
    replaced <- renviron_save(
      "GITLAB_PAT_CPHGIT_EXAMPLE_EDU",
      paste0(token, "2"),
      "cphgit.example.edu"
    )
  })
  expect_true(replaced)
  expect_match(msgs, "Replaced")

  msgs <- all_messages(renviron_save(
    "GITLAB_PAT_CPHGIT_EXAMPLE_EDU",
    token,
    "cphgit.example.edu",
    also_git_store = TRUE
  ))
  expect_false(grepl("keep = \"both\"", msgs, fixed = TRUE)) # already in both places
})

test_that("saving warns when the project's own .Renviron would hide the saved one", {
  local_renviron()
  project <- withr::local_tempdir()
  writeLines("PROJECT=1", file.path(project, ".Renviron"))
  withr::local_dir(project)
  withr::local_envvar(R_ENVIRON_USER = NA, GITHUB_PAT = NA)
  msgs <- all_messages(renviron_save(
    "GITHUB_PAT",
    "tok-123456789012345678",
    "github.com"
  ))
  expect_match(msgs, "instead of the file above")
})

test_that("read_secret() trims what was typed and treats cancelling as empty", {
  testthat::local_mocked_bindings(
    askpass = function(prompt) "  tok  ",
    .package = "askpass"
  )
  expect_equal(read_secret("p"), "tok")
  testthat::local_mocked_bindings(
    askpass = function(prompt) NULL,
    .package = "askpass"
  )
  expect_equal(read_secret("p"), "")
})

# Finding the token again ------------------------------------------------------------

test_that("a token saved for one server is found for that server only", {
  testthat::local_mocked_bindings(stored_credential = function(host) NULL)
  withr::local_envvar(
    GITLAB_PAT_GIT_EXAMPLE_EDU = "host-specific-token",
    GITLAB_PAT = NA,
    GITLAB_TOKEN = NA,
    GITHUB_PAT = NA,
    GITHUB_TOKEN = NA,
    GH_TOKEN = NA
  )
  tok <- auth_token("git.example.edu") # a host whose NAME says nothing about GitLab
  expect_equal(tok$token, "host-specific-token")
  expect_equal(tok$source, "environment variable GITLAB_PAT_GIT_EXAMPLE_EDU")
  expect_null(auth_token("other.example.edu")) # and not for any other server
})

test_that("a generic token variable is never sent to a server it does not belong to", {
  testthat::local_mocked_bindings(stored_credential = function(host) NULL)
  withr::local_envvar(
    GITLAB_PAT = "token-for-gitlab-com",
    GITHUB_PAT = "token-for-github-com",
    GITLAB_PAT_GIT_EXAMPLE_EDU = NA,
    GITLAB_TOKEN = NA,
    GITHUB_TOKEN = NA,
    GH_TOKEN = NA
  )
  expect_equal(auth_token("gitlab.com")$token, "token-for-gitlab-com")
  expect_equal(auth_token("github.com")$token, "token-for-github-com")
  # the internal servers must not receive them
  expect_null(auth_token("git.example.edu"))
  expect_null(auth_token("gitlab.mycompany.com"))
  expect_null(auth_token("ghe.corp.com"))
})

test_that("the host-specific variable beats a stored credential", {
  testthat::local_mocked_bindings(
    stored_credential = function(host) list(password = "from-credential-store")
  )
  withr::local_envvar(GITLAB_PAT_GIT_EXAMPLE_EDU = "from-renviron")
  expect_equal(auth_token("git.example.edu")$token, "from-renviron")
  withr::local_envvar(GITLAB_PAT_GIT_EXAMPLE_EDU = NA)
  expect_equal(auth_token("git.example.edu")$source, "Git credential manager")
})

# Choosing where to keep it ----------------------------------------------------------

test_that("the 'where to keep it' question has three answers and respects an explicit choice", {
  expect_equal(choose_keep("renviron"), "renviron") # no question when already decided
  local_answers("1")
  expect_equal(quiet(choose_keep("ask")), "git")
  local_answers("2")
  expect_equal(quiet(choose_keep("ask")), "renviron")
  local_answers("3")
  expect_equal(quiet(choose_keep("ask")), "both")

  msgs <- capture.output(local_answers("1"), quiet(choose_keep("ask")))
  local_answers("")
  expect_error(quiet(choose_keep("ask")), "Canceled")
})

test_that("the menu text names the trade-off", {
  local_answers("1")
  out <- capture.output(quiet(choose_keep("ask")))
  all_out <- paste(out, collapse = "\n")
  expect_match(all_out, "credential store")
  expect_match(flat(all_out), "permanent until you change or delete the line")
})

# Pasting, checking, saving -----------------------------------------------------------

good_token <- function(ch = "g") paste0("glpat-", strrep(ch, 30))

test_that("a token pasted for .Renviron is checked first, then saved, and never echoed", {
  rec <- new.env()
  path <- local_renviron()
  withr::local_envvar(GITLAB_PAT_CPHGIT_EXAMPLE_EDU = NA)
  token <- good_token()
  rec$saved_to_store <- FALSE
  mock_auth_world(
    read_secret = function(prompt) token,
    store_token = function(...) {
      rec$saved_to_store <- TRUE
    },
    api_user = function(host, provider, token) {
      list(ok = TRUE, user = "tanuki", scopes = c("api", "write_repository"))
    }
  )
  out <- capture.output({
    msgs <- all_messages({
      res <- store_and_verify("cphgit.example.edu", "gitlab", keep = "renviron")
    })
  })
  all_out <- paste(c(out, msgs), collapse = "\n")
  expect_true(res)
  expect_true(any(grepl(
    "GITLAB_PAT_CPHGIT_EXAMPLE_EDU=",
    readLines(path),
    fixed = TRUE
  )))
  expect_false(rec$saved_to_store) # .Renviron only, as asked
  expect_match(all_out, "accepted it")
  expect_match(all_out, "stays there")
  expect_false(grepl(token, all_out, fixed = TRUE))
})

test_that("a bad paste never reaches the file, and can be retried", {
  rec <- new.env()
  path <- local_renviron()
  withr::local_envvar(GITLAB_PAT_CPHGIT_EXAMPLE_EDU = NA)
  pastes <- list("two words here", good_token())
  rec$i <- 0L
  mock_auth_world(
    read_secret = function(prompt) {
      rec$i <- rec$i + 1L
      pastes[[rec$i]]
    }
  )
  local_answers("y")
  out <- capture.output({
    msgs <- all_messages({
      res <- store_and_verify("cphgit.example.edu", "gitlab", keep = "renviron")
    })
  })
  expect_true(res)
  expect_equal(rec$i, 2L)
  lines <- readLines(path)
  expect_false(any(grepl("two words", lines, fixed = TRUE)))
  expect_true(any(grepl(good_token(), lines, fixed = TRUE)))
  expect_match(paste(c(out, msgs), collapse = "\n"), "space or line break")
})

test_that("a token the server rejects is not written", {
  path <- local_renviron()
  mock_auth_world(
    read_secret = function(prompt) good_token(),
    api_user = function(host, provider, token) {
      list(ok = FALSE, user = NA_character_, scopes = NA_character_)
    }
  )
  local_answers("n")
  quiet(capture.output({
    res <- store_and_verify("cphgit.example.edu", "gitlab", keep = "renviron")
  }))
  expect_false(res)
  expect_false(file.exists(path))
})

test_that("an empty paste is reported, not saved", {
  path <- local_renviron()
  mock_auth_world(read_secret = function(prompt) "")
  local_answers("n")
  msgs <- all_messages({
    res <- store_and_verify("cphgit.example.edu", "gitlab", keep = "renviron")
  })
  expect_false(res)
  expect_match(msgs, "Nothing was pasted")
  expect_false(file.exists(path))
})

test_that("'both' saves to .Renviron and to Git's credential store", {
  rec <- new.env()
  path <- local_renviron()
  withr::local_envvar(GITLAB_PAT_CPHGIT_EXAMPLE_EDU = NA)
  rec$stored <- NULL
  rec$helper_checked <- FALSE
  mock_auth_world(
    read_secret = function(prompt) good_token(),
    store_token = function(host, user, token) {
      rec$stored <- list(host = host, user = user, token = token)
    },
    ensure_credential_helper = function(...) {
      rec$helper_checked <- TRUE
    },
    api_user = function(host, provider, token) {
      list(ok = TRUE, user = "tanuki", scopes = c("api", "write_repository"))
    }
  )
  msgs <- all_messages({
    res <- store_and_verify("cphgit.example.edu", "gitlab", keep = "both")
  })
  expect_true(res)
  expect_equal(rec$stored$host, "cphgit.example.edu")
  expect_equal(rec$stored$user, "tanuki")
  expect_equal(rec$stored$token, good_token())
  expect_true(rec$helper_checked)
  expect_true(any(grepl(
    "GITLAB_PAT_CPHGIT_EXAMPLE_EDU=",
    readLines(path),
    fixed = TRUE
  )))
  expect_false(grepl("keep = \"both\"", msgs, fixed = TRUE)) # no nudge needed: it is in both places
})

test_that("an existing sign-in copied from the GitHub CLI can go to .Renviron too", {
  path <- local_renviron()
  withr::local_envvar(GITHUB_PAT = NA)
  quiet(save_token(
    "github.com",
    "github",
    paste0("gho_", strrep("a", 36)),
    "octocat",
    "renviron"
  ))
  expect_true(any(grepl("^GITHUB_PAT=gho_", readLines(path))))
})

test_that("git.auth(keep = 'renviron') gets an internal GitLab token into .Renviron end to end", {
  local_config()
  path <- local_renviron()
  withr::local_envvar(GITLAB_PAT_CPHGIT_EXAMPLE_EDU = NA)
  token <- good_token("k")
  mock_auth_world(
    has_token_already = function(host) TRUE,
    auth_token = token_after_first_ask(
      source = "environment variable GITLAB_PAT_CPHGIT_EXAMPLE_EDU"
    ),
    read_secret = function(prompt) token,
    store_credential = function(host) stop("must not use the credential store"),
    current_credential_helper = function() character(), # a server with no credential store at all
    api_user = function(host, provider, token) {
      list(ok = TRUE, user = "tanuki", scopes = c("api", "write_repository"))
    }
  )
  quiet(git.provider("cphgit.example.edu", "gitlab"))
  out <- capture.output({
    msgs <- all_messages(git.auth("cphgit.example.edu", keep = "renviron"))
  })
  all_out <- paste(c(out, msgs), collapse = "\n")
  expect_true(any(grepl(
    paste0("GITLAB_PAT_CPHGIT_EXAMPLE_EDU=", token),
    readLines(path),
    fixed = TRUE
  )))
  expect_match(all_out, "stays there")
  expect_false(grepl(token, all_out, fixed = TRUE))
})

test_that("git.auth() rejects a keep value it does not know", {
  expect_error(git.auth("github.com", keep = "somewhere"))
})

# Taking it out again ---------------------------------------------------------------------

test_that("git.auth_remove() deletes a token easygit wrote to .Renviron", {
  rec <- new.env()
  path <- local_renviron(c(
    "A=1",
    "GITLAB_PAT_CPHGIT_EXAMPLE_EDU=tok-to-remove-12345"
  ))
  withr::local_envvar(GITLAB_PAT_CPHGIT_EXAMPLE_EDU = "tok-to-remove-12345")
  rec$asked <- 0L
  mock_auth_world(
    auth_token = function(host) {
      rec$asked <- rec$asked + 1L
      if (rec$asked == 1L) {
        list(
          token = "t",
          source = "environment variable GITLAB_PAT_CPHGIT_EXAMPLE_EDU"
        )
      } else {
        NULL
      }
    }
  )
  withr::local_options(easygit.interactive = FALSE)
  expect_error(git.auth_remove("cphgit.example.edu"), "needs a human") # asks first
  expect_true(renviron_has("GITLAB_PAT_CPHGIT_EXAMPLE_EDU"))

  rec$asked <- 0L
  msgs <- all_messages(git.auth_remove("cphgit.example.edu", confirm = FALSE))
  expect_match(msgs, "Removed")
  expect_equal(readLines(path), "A=1")
  expect_equal(Sys.getenv("GITLAB_PAT_CPHGIT_EXAMPLE_EDU"), "")
})

test_that("git.auth_remove() points at the other copy when there is one", {
  rec <- new.env()
  local_renviron(c("GITHUB_PAT=abc"))
  withr::local_envvar(GITHUB_PAT = "abc")
  mock_auth_world(
    auth_token = local({
      rec$n <- 0L
      function(host) {
        rec$n <- rec$n + 1L
        if (rec$n == 1L) {
          list(token = "t", source = "environment variable GITHUB_PAT")
        } else {
          list(token = "t2", source = "Git credential manager")
        }
      }
    })
  )
  msgs <- all_messages(git.auth_remove("github.com", confirm = FALSE))
  expect_match(msgs, "also saved in Git's credential store")
})

test_that("git.auth_remove() will not guess when the variable is not in the file", {
  local_renviron(c("OTHER=1"))
  mock_auth_world(
    auth_token = function(host) {
      list(token = "t", source = "environment variable GITLAB_PAT")
    }
  )
  expect_error(git.auth_remove("gitlab.com", confirm = FALSE), "not set in")
})
