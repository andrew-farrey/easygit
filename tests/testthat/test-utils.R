test_that("risky_files flags likely secrets but not ordinary files", {
  risky <- c(
    ".Renviron",
    ".env",
    ".env.local",
    "id_rsa",
    "keys/server.pem",
    "my_token.txt",
    ".RData",
    ".Rhistory",
    "config/credentials.json",
    ".httr-oauth"
  )
  ok <- c(
    "analysis.R",
    "README.md",
    "data/cohort.csv",
    "R/utils.R",
    "environment.yml"
  )
  expect_setequal(risky_files(c(risky, ok)), risky)
  expect_length(risky_files(character()), 0)
})

test_that("confirm_action skips prompts when confirm = FALSE", {
  expect_true(confirm_action("do a thing", confirm = FALSE))
})

test_that("confirm_action refuses to run unattended without confirm = FALSE", {
  withr::local_options(easygit.interactive = FALSE)
  expect_error(confirm_action("delete everything"), "needs a human")
})

test_that("confirm_action honors yes and no", {
  local_answers("y")
  expect_no_error(quiet(confirm_action("do a thing")))

  local_answers("n")
  expect_error(quiet(confirm_action("do a thing")), "Canceled")

  local_answers("")
  expect_error(quiet(confirm_action("do a thing")), "Canceled")
})

test_that("level 2 confirmation needs the typed phrase", {
  local_answers("y", "I understand")
  expect_no_error(quiet(confirm_action("rewrite history", level = 2L)))

  local_answers("y", "sure")
  expect_error(quiet(confirm_action("rewrite history", level = 2L)), "Canceled")

  local_answers("n")
  expect_error(quiet(confirm_action("rewrite history", level = 2L)), "Canceled")
})

test_that("fmt_ago gives friendly relative times", {
  now <- as.POSIXct("2026-06-15 12:00:00", tz = "UTC")
  expect_equal(fmt_ago(now - 10, now), "just now")
  expect_equal(fmt_ago(now - 300, now), "5 min ago")
  expect_equal(fmt_ago(now - 3 * 3600, now), "3 hr ago")
  expect_equal(fmt_ago(now - 2 * 86400, now), "2 days ago")
  expect_equal(
    fmt_ago(as.POSIXct("2020-01-02 00:00:00", tz = "UTC"), now),
    "2020-01-02"
  )
})

test_that("explain_error adds a next step that fits the failure", {
  expect_error(
    explain_error(
      simpleError("remote: Invalid username or password (401)"),
      "push"
    ),
    "sign-in problem"
  )
  expect_error(
    explain_error(simpleError("could not resolve host: github.com"), "push"),
    "connection problem"
  )
  expect_error(
    explain_error(simpleError("rejected: non-fast-forward"), "push"),
    "git.pull"
  )
  expect_error(
    explain_error(simpleError("something odd"), "push"),
    "Could not push"
  )
})

test_that("repo_root explains how to start a repository", {
  expect_error(repo_root(tempfile()), "git.init")
})

test_that("git_cli reports failures readably", {
  repo <- local_repo()
  expect_error(
    git_cli(c("definitely-not-a-command"), repo),
    "Git reported a problem"
  )
  expect_equal(
    git_cli(c("definitely-not-a-command"), repo, ok_fail = TRUE)$status != 0,
    TRUE
  )
})

test_that("declining at the console ends quietly, elsewhere it is still an error", {
  # Not at the console: an ordinary error, caught like any other
  err <- expect_error(cancel(), "Canceled")
  expect_s3_class(err, "easygit_canceled")
  expect_equal(tryCatch(cancel(), error = \(e) "handled"), "handled")

  # At the console: a note and a return to the prompt, with no error message
  testthat::local_mocked_bindings(
    at_console = function() TRUE,
    signal_cancel = function(cnd) NULL
  )
  out <- withRestarts(
    {
      msgs <- all_messages(cancel())
      "not reached"
    },
    abort = function() "back at the prompt"
  )
  expect_equal(out, "back at the prompt")
})

test_that("example, sample and template copies of env files are not secrets", {
  safe <- c(
    ".Renviron.example",
    ".env.example",
    ".env.sample",
    ".Renviron.template",
    "config/.Renviron.example"
  )
  real <- c(".Renviron", ".env", ".env.local", ".Renviron.local", "x/.env")
  expect_length(risky_files(safe), 0)
  expect_setequal(risky_files(real), real)
})

test_that("read_answer() reads a line from the console", {
  testthat::local_mocked_bindings(
    readline = function(prompt) "typed",
    .package = "base"
  )
  expect_equal(read_answer("Say something: "), "typed")
})

test_that("repo_info() gives NA fields for a repository with no commits", {
  testthat::local_mocked_bindings(
    git_info = function(...) stop("no commits"),
    .package = "gert"
  )
  info <- repo_info(".")
  expect_named(
    info,
    c("branch", "upstream", "upstream_ref", "remote", "commit")
  )
  expect_true(all(is.na(unlist(info))))
})

test_that("git_dir() follows the pointer a linked worktree keeps in .git", {
  root <- withr::local_tempdir()
  expect_equal(git_dir(root), file.path(root, ".git"))

  writeLines("gitdir: /elsewhere/.git/worktrees/w", file.path(root, ".git"))
  expect_equal(git_dir(root), "/elsewhere/.git/worktrees/w")

  writeLines("gitdir: C:/elsewhere/.git/worktrees/w", file.path(root, ".git"))
  expect_equal(git_dir(root), "C:/elsewhere/.git/worktrees/w")

  writeLines("gitdir: ../main/.git/worktrees/w", file.path(root, ".git"))
  expect_equal(git_dir(root), file.path(root, "../main/.git/worktrees/w"))

  writeLines("not a pointer", file.path(root, ".git"))
  expect_equal(git_dir(root), file.path(root, ".git"))
})

test_that("operation_in_progress() recognises a cherry-pick", {
  repo <- local_repo()
  file.create(file.path(git_dir(repo), "CHERRY_PICK_HEAD"))
  expect_equal(operation_in_progress(repo), "cherry-pick")
})

test_that("git_cli() explains itself when the git program is missing", {
  testthat::local_mocked_bindings(git_available = function() FALSE)
  expect_error(git_cli("status", "."), "needs the .git. program")
})

test_that("a clash with local changes is explained", {
  err <- simpleError("local changes would conflict with the checkout")
  expect_error(explain_error(err, "switch branches"), "git.stash")
})

test_that("ask_yes_no() asks again until it gets a yes or a no", {
  local_answers("maybe", "yes")
  msgs <- all_messages({
    res <- ask_yes_no("Sure?")
  })
  expect_match(msgs, "Please answer")
  expect_true(res)
})

test_that("cancel() ends quietly at the console and as an error elsewhere", {
  testthat::local_mocked_bindings(signal_cancel = function(cnd) invisible())
  expect_error(cancel("Stopped."), "Stopped.", class = "easygit_canceled")

  testthat::local_mocked_bindings(at_console = function() TRUE)
  out <- withRestarts(
    {
      msgs <- all_messages(cancel("Stopped."))
      "not reached"
    },
    abort = function() "restarted"
  )
  expect_equal(out, "restarted")
})

test_that("at_console() is false while tests run", {
  expect_false(at_console())
})

test_that("a long list of details is cut after fifteen", {
  local_answers("y")
  out <- paste(
    utils::capture.output(quiet(
      confirm_action("do a lot", details = paste("file", 1:20))
    )),
    collapse = "
"
  )
  expect_match(out, "and 5 more")
  expect_false(grepl("file 16", out, fixed = TRUE))
})

test_that("times further back than two weeks are shown as dates", {
  now <- as.POSIXct("2026-12-09 12:00:00", tz = "UTC")
  expect_equal(fmt_ago(now - 86400 * 20, now), "2026-11-19")
  expect_true(is.na(fmt_ago(NA, now)))
})
