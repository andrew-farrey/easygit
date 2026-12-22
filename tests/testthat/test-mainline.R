local_merge_pick <- function(env = parent.frame()) {
  repo <- local_repo(env = env)
  git_cli(c("branch", "release"), repo)
  quiet(git.branch_new("topic", repo = repo))
  write_file(repo, "topic.txt", c("one", "two"))
  quiet(git.commit("Topic work", repo = repo))
  quiet(git.switch("main", repo = repo))
  write_file(repo, "main.txt", "main")
  quiet(git.commit("Main work", repo = repo))
  git_cli(c("merge", "--no-ff", "-m", "Merge topic", "topic"), repo)
  quiet(git.switch("release", repo = repo))
  repo
}

test_that("parent order and stats follow each tree comparison", {
  skip_if_not(git_available())
  repo <- local_merge_pick()
  parents <- quiet(git.parents("main", repo))
  expect_s3_class(parents, "tbl_df")
  expect_identical(parents$parent, 1:2)
  expect_identical(
    parents$commit,
    c(cherry_revision("main^1", repo), cherry_revision("topic", repo))
  )
  expect_identical(parents$subject, c("Main work", "Topic work"))
  expect_identical(parents$files_changed, c(1L, 1L))
  expect_identical(parents$additions, c(2L, 1L))
  expect_identical(parents$deletions, c(0L, 0L))
  expect_identical(quiet(git.parents("topic", repo))$parent, 1L)
  expect_identical(quiet(git.parents(repo = repo)), parents[0, ])
})

test_that("mainline 1 copies the integrated topic as an ordinary commit", {
  skip_if_not(git_available())
  repo <- local_merge_pick()
  start <- repo_info(repo)$commit
  expect_output(
    expect_true(quiet(git.cherry_pick("main", FALSE, repo, mainline = 1))),
    "topic[.]txt"
  )
  expect_identical(quiet(git.parents(repo = repo))$commit, start)
  expect_true(file.exists(file.path(repo, "topic.txt")))
  expect_false(file.exists(file.path(repo, "main.txt")))
})

test_that("guided selection can cancel or use parent 2", {
  skip_if_not(git_available())
  repo <- local_merge_pick()
  start <- repo_info(repo)$commit
  local_answers("", "2", "no", "2", "yes")
  expect_error(
    quiet(git.cherry_pick("main", repo = repo)),
    class = "easygit_canceled"
  )
  expect_error(
    quiet(git.cherry_pick("main", repo = repo)),
    class = "easygit_canceled"
  )
  expect_identical(repo_info(repo)$commit, start)
  expect_output(
    expect_true(quiet(git.cherry_pick("main", repo = repo))),
    "main[.]txt"
  )
  expect_true(file.exists(file.path(repo, "main.txt")))
  expect_false(file.exists(file.path(repo, "topic.txt")))
})

test_that("a baseline is mandatory and applies only to one named merge", {
  skip_if_not(git_available())
  repo <- local_merge_pick()
  withr::local_options(easygit.interactive = FALSE)
  start <- repo_info(repo)$commit
  expect_error(quiet(git.cherry_pick("main", repo = repo)), "mainline")
  for (bad in list(
    NULL,
    NA,
    NA_real_,
    Inf,
    0,
    -1,
    1.1,
    3L,
    "1",
    TRUE,
    1:2,
    numeric()
  )) {
    expect_error(quiet(git.cherry_pick("main", FALSE, repo, bad)), "mainline")
  }
  expect_error(git.cherry_pick("topic", FALSE, repo, 1), "single merge")
  expect_error(
    git.cherry_pick(c("topic", "main"), FALSE, repo, 1),
    "merge commit"
  )
  expect_error(git.cherry_pick("release..main", FALSE, repo, 2), "merge commit")
  git_cli(c("tag", "main", "topic"), repo)
  expect_error(git.cherry_pick("main", FALSE, repo, 1), "unambiguously")
  expect_identical(repo_info(repo)$commit, start)
  expect_true(is.na(operation_in_progress(repo)))
})

test_that("only files added against the selected baseline trigger protection", {
  skip_if_not(git_available())
  repo <- local_merge_pick()
  write_file(repo, ".gitignore", "topic.txt")
  quiet(git.commit("Ignore local copy", repo = repo))
  path <- write_file(repo, "topic.txt", "private")
  expect_error(quiet(git.cherry_pick("main", FALSE, repo, 1)), "overwrite")
  expect_true(quiet(git.cherry_pick("main", FALSE, repo, 2)))
  expect_identical(readLines(path), "private")
  expect_false(quiet(git.cherry_pick("main", FALSE, repo, 2)))
  expect_true(quiet(git.cherry_skip(FALSE, repo)))
  expect_true(is.na(operation_in_progress(repo)))
})

test_that("manual merge resolutions survive picking and conflicts can be recovered", {
  skip_if_not(git_available())
  repo <- local_repo()
  quiet(git.branch_new("topic", repo = repo))
  write_file(repo, "README.md", "topic")
  quiet(git.commit("Topic version", repo = repo))
  quiet(git.switch("main", repo = repo))
  write_file(repo, "README.md", "main")
  quiet(git.commit("Main version", repo = repo))
  git_cli(c("branch", "release"), repo)
  git_cli(c("merge", "topic"), repo, ok_fail = TRUE)
  write_file(repo, "README.md", "manual resolution")
  quiet(git.stage("README.md", repo = repo))
  quiet(git.continue(repo))
  quiet(git.switch("release", repo = repo))
  expect_true(quiet(git.cherry_pick("main", FALSE, repo, 1)))
  expect_identical(readLines(file.path(repo, "README.md")), "manual resolution")
  write_file(repo, "README.md", "release")
  quiet(git.commit("Local edit", repo = repo))
  start <- repo_info(repo)$commit
  expect_false(quiet(git.cherry_pick("main", FALSE, repo, 1)))
  expect_true(quiet(git.abort(FALSE, repo)))
  expect_identical(repo_info(repo)$commit, start)
  expect_false(quiet(git.cherry_pick("main", FALSE, repo, 1)))
  write_file(repo, "README.md", "combined")
  quiet(git.stage("README.md", repo = repo))
  expect_true(quiet(git.continue(repo)))
  expect_identical(readLines(file.path(repo, "README.md")), "combined")
})

test_that("three parents require an explicit baseline and double confirmation", {
  skip_if_not(git_available())
  repo <- local_merge_pick()
  quiet(git.branch_new("other", repo = repo))
  write_file(repo, "other.txt")
  quiet(git.commit("Other work", repo = repo))
  git_cli(c("checkout", "-b", "combined", "main^1"), repo)
  git_cli(c("merge", "--no-ff", "-m", "Combine", "topic", "other"), repo)
  quiet(git.switch("release", repo = repo))
  expect_identical(quiet(git.parents("combined", repo))$parent, 1:3)
  local_answers("yes", "no", "yes", "I understand")
  expect_error(quiet(git.cherry_pick("combined", repo = repo)), "mainline")
  expect_error(
    quiet(git.cherry_pick("combined", FALSE, repo, 3)),
    "double confirmation"
  )
  expect_error(
    quiet(git.cherry_pick("combined", TRUE, repo, 3)),
    class = "easygit_canceled"
  )
  expect_true(quiet(git.cherry_pick("combined", TRUE, repo, 3)))
  expect_false(file.exists(file.path(repo, "other.txt")))
  expect_true(all(file.exists(file.path(repo, c("main.txt", "topic.txt")))))
})
