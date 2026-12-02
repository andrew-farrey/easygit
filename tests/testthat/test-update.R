test_that("git.update() catches a feature branch up with the server's main", {
  d <- local_diverged()
  quiet(git.branch_new("feature", repo = d$repo))
  msgs <- all_messages(git.update(repo = d$repo))
  expect_match(msgs, "origin/main")
  expect_match(msgs, "Merged")
  expect_true(file.exists(file.path(d$repo, "theirs.R")))
  expect_true(file.exists(file.path(d$repo, "mine.R")))
  expect_equal(git.branch(repo = d$repo)$name[1], "feature")
})

test_that("git.update() stops on conflicts and leaves them to the person", {
  d <- local_diverged(conflict = TRUE)
  quiet(git.branch_new("feature", repo = d$repo))
  res <- quiet_out(quiet(git.update(repo = d$repo)))
  expect_false(res)
  expect_equal(quiet(git.conflicts(repo = d$repo))$our, "README.md")
})

test_that("git.update() names a branch, and explains one the server lacks", {
  d <- local_diverged()
  quiet(git.branch_new("feature", repo = d$repo))
  expect_error(git.update("nope", repo = d$repo), "no branch called")
  expect_true(quiet(git.update("main", repo = d$repo)))
})

test_that("git.update() needs a remote", {
  repo <- local_repo()
  expect_error(git.update(repo = repo), "no remote")
})
