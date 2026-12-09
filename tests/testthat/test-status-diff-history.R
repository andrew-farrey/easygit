test_that("git.status() describes a clean repository", {
  repo <- local_repo()
  st <- git.status(repo = repo)
  expect_s3_class(st, "tbl_df")
  expect_s3_class(st, "easygit_status")
  expect_equal(nrow(st), 0)
  expect_equal(attr(st, "branch"), "main")
  expect_output(print(st), "Nothing to commit")
})

test_that("git.status() classifies new, modified and staged files", {
  repo <- local_repo()
  write_file(repo, "README.md", "changed")
  write_file(repo, "new.R", "x <- 1")
  write_file(repo, "staged.R", "y <- 2")
  quiet(git.add("staged.R", repo = repo))

  st <- git.status(repo = repo)
  expect_named(st, c("file", "status", "staged"))
  expect_equal(st$status[st$file == "README.md"], "modified")
  expect_equal(st$status[st$file == "new.R"], "new")
  expect_true(st$staged[st$file == "staged.R"])
  expect_false(st$staged[st$file == "new.R"])
  # staged files sort first
  expect_equal(st$file[1], "staged.R")

  out <- paste(capture.output(print(st)), collapse = "\n")
  expect_match(out, "Ready to commit")
  expect_match(out, "Changed, not staged")
  expect_match(out, "New files")
})

test_that("git.status() works from a subfolder and before the first commit", {
  repo <- local_repo()
  write_file(repo, "sub/a.R", "1")
  # Like Git, a brand-new folder is reported as one entry
  expect_equal(git.status(repo = file.path(repo, "sub"))$file, "sub/")

  empty <- tempfile("empty-")
  quiet(git.init(empty))
  withr::defer(unlink(empty, recursive = TRUE))
  st <- git.status(repo = empty)
  expect_true(is.na(attr(st, "branch")))
  expect_output(print(st), "no commits yet")
})

test_that("git.status() reports unpushed commits and divergence", {
  repo <- local_repo(remote = TRUE)
  expect_output(print(git.status(repo = repo)), "Up to date")

  write_file(repo, "a.R")
  quiet(suppressWarnings(git.commit("local work", repo = repo)))
  st <- git.status(repo = repo)
  expect_equal(attr(st, "ahead"), 1L)
  expect_output(print(st), "1 local commit not pushed")
})

test_that("git.diff() summarizes changes in a tibble and keeps the patch", {
  repo <- local_repo()
  write_file(repo, "README.md", c("one", "two", "three"))

  d <- git.diff(repo = repo)
  expect_s3_class(d, "easygit_diff")
  expect_equal(d$file, "README.md")
  expect_equal(d$additions, 3L)
  expect_gte(d$deletions, 1L)
  expect_match(attr(d, "patch"), "@@")
  expect_output(print(d), "1 file changed")
})

test_that("git.diff() separates staged from unstaged changes", {
  repo <- local_repo()
  write_file(repo, "README.md", "staged edit")
  quiet(git.add("README.md", repo = repo))
  write_file(repo, "other.R", "tracked later")

  expect_equal(nrow(git.diff(what = "staged", repo = repo)), 1)
  expect_equal(nrow(git.diff(what = "unstaged", repo = repo)), 0)

  quiet(git.unstage(repo = repo))
  expect_equal(nrow(git.diff(what = "staged", repo = repo)), 0)
  expect_equal(nrow(git.diff(what = "unstaged", repo = repo)), 1)
  expect_equal(nrow(git.diff(file = "nothing-here.R", repo = repo)), 0)
  expect_output(
    print(git.diff(file = "nothing-here.R", repo = repo)),
    "No differences"
  )
})

test_that("git.diff() rejects an unknown `what`", {
  repo <- local_repo()
  expect_error(git.diff(what = "everything", repo = repo))
})

test_that("git.history() returns a tidy tibble newest first", {
  repo <- local_repo()
  write_file(repo, "a.R")
  quiet(git.commit("Add a", repo = repo))
  write_file(repo, "b.R")
  quiet(git.commit("Add b", repo = repo))

  h <- git.history(repo = repo)
  expect_s3_class(h, "tbl_df")
  expect_equal(h$message, c("Add b", "Add a", "Start the practice project"))
  expect_equal(nchar(h$commit), c(7, 7, 7))
  expect_true(all(nchar(h$id) == 40))
  expect_equal(nrow(git.history(n = 1, repo = repo)), 1)
  expect_equal(git.history(file = "a.R", repo = repo)$message, "Add a")
  # No remote branch to compare with, so pushed is unknown
  expect_true(all(is.na(h$pushed)))
})

test_that("git.history() marks commits that are only local", {
  repo <- local_repo(remote = TRUE)
  write_file(repo, "a.R")
  quiet(git.commit("Local only", repo = repo))

  h <- git.history(repo = repo)
  expect_equal(h$pushed, c(FALSE, TRUE))
  expect_output(print(h), "local only")

  quiet(git.push(repo = repo))
  expect_true(all(git.history(repo = repo)$pushed))
})

test_that("git.history() copes with an empty repository", {
  empty <- tempfile("empty-")
  quiet(git.init(empty))
  withr::defer(unlink(empty, recursive = TRUE))
  h <- suppressMessages(git.history(repo = empty))
  expect_equal(nrow(h), 0)
  expect_s3_class(h, "tbl_df")
})

test_that("an empty history prints nothing, and local-only commits get an explanation", {
  expect_silent(print(structure(
    tibble::tibble(),
    class = c("easygit_history", "tbl_df", "tbl", "data.frame")
  )))
  repo <- local_repo(remote = TRUE)
  write_file(repo, "a.R")
  quiet(git.commit("Not pushed", repo = repo))
  out <- paste(
    utils::capture.output(print(git.history(repo = repo))),
    collapse = "\n"
  )
  expect_match(out, "local only")
  expect_match(out, "Run .git.push..")
})
