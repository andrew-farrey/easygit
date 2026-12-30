# Commands typed while something is half finished.

# main and feature both edit README.md, so combining them conflicts
local_two_sides <- function(env = parent.frame()) {
  repo <- local_repo(env = env)
  quiet(git.branch_new("feature", repo = repo))
  write_file(repo, "README.md", "feature")
  quiet(git.commit("Feature edit", repo = repo))
  quiet(git.switch("main", repo = repo))
  write_file(repo, "README.md", "main")
  quiet(git.commit("Main edit", repo = repo))
  repo
}

local_conflict <- function(env = parent.frame()) {
  repo <- local_two_sides(env = env)
  quiet_out(quiet(git.merge("feature", repo = repo)))
  repo
}

test_that("git.commit() and git.unstage() refuse, not crash, on a conflict", {
  repo <- local_conflict()
  before <- head_id(repo)
  expect_error(git.commit("oops", repo = repo), "conflict")
  expect_error(git.unstage(repo = repo), "conflict")
  expect_equal(head_id(repo), before)
})

test_that("git.commit() will not save conflict markers", {
  repo <- local_conflict()
  quiet(git.stage(repo = repo))
  before <- head_id(repo)
  expect_error(git.commit("oops", repo = repo), "marker")
  # Fixing the file without staging it must not slip the old version through
  write_file(repo, "README.md", "both")
  expect_error(git.commit("oops", repo = repo), "marker")
  expect_equal(head_id(repo), before)
  quiet(git.add(repo = repo))
  quiet(git.commit("Merged by hand", repo = repo))
  expect_equal(n_parents(repo), 2)
})

test_that("git.merge_abort() leaves a rebase alone", {
  repo <- local_two_sides()
  quiet_out(quiet(git.rebase("feature", confirm = FALSE, repo = repo)))
  expect_error(git.merge_abort(confirm = FALSE, repo = repo), "git.abort")
  expect_equal(operation_in_progress(repo), "rebase")
})

test_that("a conflicted squash merge can be aborted", {
  repo <- local_two_sides()
  quiet_out(quiet(git.merge("feature", squash = TRUE, repo = repo)))
  expect_false(quiet_out(quiet(git.continue(repo = repo))))
  expect_true(quiet(git.abort(confirm = FALSE, repo = repo)))
  expect_equal(nrow(quiet(git.conflicts(repo = repo))), 0)
  expect_equal(readLines(file.path(repo, "README.md")), "main")
})

test_that("git.merge(ff = 'never') reports a refusal as a failure", {
  repo <- local_repo()
  quiet(git.branch_new("feature", repo = repo))
  write_file(repo, "new.R", "theirs")
  quiet(git.commit("Add new.R", repo = repo))
  quiet(git.switch("main", repo = repo))
  write_file(repo, "new.R", "my untracked")
  before <- head_id(repo)
  expect_error(quiet(git.merge("feature", ff = "never", repo = repo)), "new.R")
  expect_equal(head_id(repo), before)
})
