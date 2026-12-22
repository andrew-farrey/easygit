test_that("a pick cannot replace an ignored local file", {
  skip_if_not(git_available())
  repo <- local_repo()
  quiet(git.branch_new("topic", repo = repo))
  write_file(repo, "first.txt")
  quiet(git.commit("First", repo = repo))
  write_file(repo, "local.txt", "incoming")
  quiet(git.commit("Add file", repo = repo))
  quiet(git.switch("main", repo = repo))
  write_file(repo, ".gitignore", "local.txt")
  quiet(git.commit("Ignore local file", repo = repo))
  path <- write_file(repo, "local.txt", "mine")
  expect_error(git.cherry_pick("main..topic", FALSE, repo), "overwrite")
  expect_false(file.exists(file.path(repo, "first.txt")))
  expect_identical(readLines(path), "mine")
})

test_that("cherry distinguishes equivalent patches from shared history", {
  skip_if_not(git_available())
  repo <- local_repo()
  expect_error(git.cherry(repo = repo), "No upstream")
  empty <- quiet(git.cherry("main", repo = repo))
  expect_identical(empty$equivalent, logical())
  expect_identical(empty$commit, character())
  quiet(git.branch_new("feature", repo = repo))
  write_file(repo, "rate.R")
  quiet(git.commit("Fix rate", repo = repo))
  write_file(repo, "plot.R")
  quiet(git.commit("Add plot", repo = repo))
  quiet(git.switch("main", repo = repo))
  write_file(repo, "notes.txt")
  quiet(git.commit("Notes", repo = repo))
  changes <- quiet(git.cherry("main", "feature", repo = repo))
  expect_identical(changes$subject, c("Fix rate", "Add plot"))
  expect_identical(changes$sign, c("+", "+"))
  expect_identical(
    quiet(git.cherry("main", "feature", "feature~1", repo))$subject,
    "Add plot"
  )
  withr::local_options(easygit.interactive = FALSE)
  expect_error(quiet(git.cherry_pick("feature", repo = repo)), "confirm")
  expect_true(quiet(git.cherry_pick(changes$commit[[1]], FALSE, repo)))
  expect_false(file.exists(file.path(repo, "plot.R")))
  expect_identical(
    quiet(git.cherry("main", "feature", repo = repo))$equivalent,
    c(TRUE, FALSE)
  )
  expect_false(quiet(git.cherry_pick("feature~1", FALSE, repo)))
  expect_true(quiet(git.abort(FALSE, repo)))
})

test_that("a paused pick can be abandoned or resolved", {
  skip_if_not(git_available())
  repo <- local_repo()
  quiet(git.branch_new("topic", repo = repo))
  write_file(repo, "README.md", "topic")
  quiet(git.commit("Topic", repo = repo))
  quiet(git.switch("main", repo = repo))
  write_file(repo, "README.md", "main")
  expect_error(git.cherry_pick("topic", FALSE, repo), "uncommitted")
  quiet(git.commit("Main", repo = repo))
  expect_false(quiet(git.cherry_pick("topic", FALSE, repo)))
  expect_identical(operation_in_progress(repo), "cherry-pick")
  expect_error(git.cherry_pick("topic", FALSE, repo), "already in progress")
  expect_true(quiet(git.abort(FALSE, repo)))
  expect_identical(readLines(file.path(repo, "README.md")), "main")
  expect_false(quiet(git.cherry_pick("topic", FALSE, repo)))
  write_file(repo, "README.md", "combined")
  quiet(git.stage("README.md", repo = repo))
  expect_true(quiet(git.continue(repo)))
  expect_true(is.na(operation_in_progress(repo)))
})

test_that("cherry validates revisions and uses the configured upstream", {
  skip_if_not(git_available())
  repo <- local_repo(remote = TRUE)
  write_file(repo, "notes.txt")
  quiet(git.commit("Notes", repo = repo))
  expect_identical(quiet(git.cherry(repo = repo))$subject, "Notes")
  for (invalid in list(
    character(),
    NA_character_,
    "",
    "main...",
    "..HEAD",
    "main..",
    "main...HEAD",
    "a..b..c",
    "--abort"
  )) {
    expect_error(git.cherry_pick(invalid, FALSE, repo), "Supply|two-dot")
  }
  expect_error(git.cherry_skip(FALSE, repo), "no paused")
  expect_error(git.cherry("--help", repo = repo), "Supply one")
  expect_error(git.cherry_pick("HEAD..HEAD", FALSE, repo), "no commits")
  expect_error(
    git.cherry_pick(c("main", "HEAD"), FALSE, repo),
    "more than once"
  )
})

local_cherry_series <- function(env = parent.frame()) {
  repo <- local_repo(env = env)
  quiet(git.branch_new("topic", repo = repo))
  write_file(repo, "first.txt")
  quiet(git.commit("First", repo = repo))
  write_file(repo, "README.md", "source")
  quiet(git.commit("Second", repo = repo))
  write_file(repo, "last.txt")
  quiet(git.commit("Third", repo = repo))
  quiet(git.switch("main", repo = repo))
  repo
}

test_that("changing branches during confirmation cancels the pick", {
  skip_if_not(git_available())
  repo <- local_cherry_series()
  withr::local_options(easygit.interactive = TRUE)
  testthat::local_mocked_bindings(
    read_answer = function(prompt) {
      git_cli(c("checkout", "-b", "elsewhere"), repo)
      "yes"
    }
  )
  expect_error(
    quiet(git.cherry_pick("main..topic", repo = repo)),
    "destination changed"
  )
  expect_false(file.exists(file.path(repo, "first.txt")))
})

test_that("explicit picks keep caller order and ranges expand in place", {
  skip_if_not(git_available())
  repo <- local_cherry_series()
  selection <- c("topic", "topic~2^..topic~1")
  withr::local_options(easygit.interactive = FALSE)
  expect_error(quiet(git.cherry_pick(selection, repo = repo)), "confirm")
  expect_error(
    git.cherry_pick(c("main..topic", "topic~1"), FALSE, repo),
    "more than once"
  )
  expect_error(
    git.cherry_pick(c("topic~2", "unknown-ref"), FALSE, repo),
    "Cannot resolve"
  )
  expect_false(file.exists(file.path(repo, "first.txt")))
  expect_true(quiet(git.cherry_pick(selection, FALSE, repo)))
  expect_identical(
    trimws(git_cli(c("log", "-3", "--format=%s"), repo)$stdout),
    "Second\nFirst\nThird"
  )
})

test_that("a range with a merge is rejected before applying anything", {
  skip_if_not(git_available())
  repo <- local_cherry_series()
  git_cli(c("merge", "--no-ff", "--no-edit", "topic"), repo)
  expect_error(git.cherry_pick("main~1..main", FALSE, repo), "merge commit")
  expect_true(is.na(operation_in_progress(repo)))
})

test_that("abort rolls back a range and continue finishes the remaining picks", {
  skip_if_not(git_available())
  repo <- local_cherry_series()
  write_file(repo, "README.md", "destination")
  quiet(git.commit("Destination", repo = repo))
  before <- repo_info(repo)$commit
  expect_false(quiet(git.cherry_pick("main..topic", FALSE, repo)))
  expect_true(file.exists(file.path(repo, "first.txt")))
  expect_false(file.exists(file.path(repo, "last.txt")))
  expect_false(quiet(git.continue(repo)))
  expect_true(quiet(git.abort(FALSE, repo)))
  expect_identical(repo_info(repo)$commit, before)
  expect_false(file.exists(file.path(repo, "first.txt")))
  expect_false(quiet(git.cherry_pick("main..topic", FALSE, repo)))
  write_file(repo, "README.md", "combined")
  quiet(git.stage("README.md", repo = repo))
  expect_true(quiet(git.continue(repo)))
  expect_true(file.exists(file.path(repo, "last.txt")))
  expect_identical(readLines(file.path(repo, "README.md")), "combined")
  expect_true(is.na(operation_in_progress(repo)))
})

test_that("skipping an empty pick keeps prior work and applies later commits", {
  skip_if_not(git_available())
  repo <- local_cherry_series()
  write_file(repo, "README.md", "source")
  quiet(git.commit("Equivalent change", repo = repo))
  expect_false(quiet(git.cherry_pick(
    c("topic~2", "topic~1", "topic"),
    FALSE,
    repo
  )))
  withr::local_options(easygit.interactive = FALSE)
  expect_error(quiet(git.cherry_skip(repo = repo)), "confirm")
  expect_true(quiet(git.cherry_skip(FALSE, repo)))
  expect_true(all(file.exists(file.path(repo, c("first.txt", "last.txt")))))
  expect_identical(
    trimws(git_cli(c("log", "-2", "--format=%s"), repo)$stdout),
    "Third\nFirst"
  )
  expect_true(is.na(operation_in_progress(repo)))
})
