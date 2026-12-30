# Commands that could lose or misreport commits.

test_that("git.branch_rename(server = TRUE) keeps teammates' commits", {
  repo <- local_repo(remote = TRUE)
  quiet(git.branch_new("old", repo = repo))
  quiet(git.push(repo = repo))
  other <- local_clone(repo)
  quiet(git.switch("old", repo = other))
  write_file(other, "theirs.R", "1")
  quiet(git.commit_push("Teammate work", repo = other))
  testthat::local_mocked_bindings(
    provider_context = function(...) list(),
    server_default_branch = function(...) "main"
  )
  expect_error(
    quiet(git.branch_rename(
      "new",
      server = TRUE,
      confirm = FALSE,
      repo = repo
    )),
    "git.pull"
  )
  expect_true("old" %in% git.branch(repo = repo)$name)
  refs <- gert::git_remote_ls(remote = "origin", repo = repo)$ref
  expect_true("refs/heads/old" %in% refs)
})

# A server holding request 1, and a repository that has checked it out once
local_request <- function(env = parent.frame()) {
  repo <- local_repo(remote = TRUE, env = env)
  other <- local_clone(repo, env = env)
  write_file(other, "request.R", "1")
  quiet(git.commit("Request work", repo = other))
  git_cli(c("push", "-q", "origin", "HEAD:refs/pull/1/head"), other)
  testthat::local_mocked_bindings(
    provider_context = function(...) list(provider = "github", url = "x"),
    mr_target = function(ctx, id, ...) list(id = id),
    .env = env
  )
  quiet(git.mr_checkout(1, repo = repo))
  list(repo = repo, other = other)
}

test_that("git.mr_checkout() again keeps your commits on the request branch", {
  x <- local_request()
  write_file(x$repo, "mine.R", "1")
  quiet(git.commit("My review note", repo = x$repo))
  before <- head_id(x$repo)
  quiet(git.mr_checkout(1, repo = x$repo))
  expect_equal(head_id(x$repo), before)
  expect_equal(nrow(gert::git_status(repo = x$repo)), 0)
})

test_that("git.mr_checkout() again brings in the author's new commits", {
  x <- local_request()
  write_file(x$other, "more.R", "2")
  quiet(git.commit("More work", repo = x$other))
  git_cli(c("push", "-q", "origin", "HEAD:refs/pull/1/head"), x$other)
  quiet(git.mr_checkout(1, repo = x$repo))
  expect_equal(head_id(x$repo), head_id(x$other))
  expect_true(file.exists(file.path(x$repo, "more.R")))
})

test_that("git.pull() and git.fetch() use the remote you name", {
  repo <- local_repo(remote = TRUE)
  second <- local_bare_remote()
  quiet(git.remote_add(second, name = "second", repo = repo))
  base <- head_id(repo)
  write_file(repo, "a.R", "1")
  quiet(git.commit("Only on second", repo = repo))
  git_cli(c("push", "-q", "second", "main"), repo)
  git_cli(c("reset", "-q", "--hard", base), repo)
  expect_equal(quiet(git.fetch(remote = "second", repo = repo)), 1)
  expect_true(quiet(git.pull(remote = "second", repo = repo)))
  expect_true(file.exists(file.path(repo, "a.R")))
})

test_that("git.rebase() moves a branch that is only behind", {
  repo <- local_repo()
  quiet(git.branch_new("old", switch = FALSE, repo = repo))
  write_file(repo, "a.R", "1")
  quiet(git.commit("a", repo = repo))
  quiet(git.switch("old", repo = repo))
  quiet(git.rebase("main", confirm = FALSE, repo = repo))
  expect_true(file.exists(file.path(repo, "a.R")))
})

test_that("git.undo() takes back a soft or mixed git.reset()", {
  for (mode in c("soft", "mixed")) {
    repo <- local_repo()
    write_file(repo, "a.R", "1")
    quiet(git.commit("a", repo = repo))
    before <- head_id(repo)
    quiet(git.reset("HEAD~1", mode = mode, confirm = FALSE, repo = repo))
    expect_true(quiet(git.undo(confirm = FALSE, repo = repo)))
    expect_equal(head_id(repo), before)
    expect_equal(nrow(gert::git_status(repo = repo)), 0)
  }
})

test_that("git.undo() after a reset still protects later edits", {
  repo <- local_repo()
  write_file(repo, "a.R", "1")
  quiet(git.commit("a", repo = repo))
  quiet(git.reset("HEAD~1", confirm = FALSE, repo = repo))
  write_file(repo, "a.R", "edited since")
  expect_error(git.undo(confirm = FALSE, repo = repo), "uncommitted")
  expect_equal(readLines(file.path(repo, "a.R")), "edited since")
})

test_that("git.amend() refuses a commit that another branch has pushed", {
  repo <- local_repo(remote = TRUE)
  quiet(git.branch_new("work", repo = repo))
  before <- head_id(repo)
  expect_error(
    git.amend("rewritten", confirm = FALSE, repo = repo),
    "already on the remote"
  )
  expect_equal(head_id(repo), before)
})

test_that("git.tag() lists the newest version first", {
  repo <- local_repo()
  for (tag in c("v0.2.0", "v0.10.0", "v0.9.0")) {
    quiet(git.tag_new(tag, repo = repo))
  }
  expect_equal(git.tag(repo = repo)$name, c("v0.10.0", "v0.9.0", "v0.2.0"))
})

test_that("git.unstage() and git.discard() accept a folder", {
  repo <- local_repo()
  write_file(repo, "R/a.R", "1")
  quiet(git.add("R", repo = repo))
  expect_equal(quiet(git.unstage("R", repo = repo)), "R/a.R")
  quiet(git.commit("a", repo = repo))
  write_file(repo, "R/a.R", "2")
  expect_equal(
    quiet(git.discard("R", confirm = FALSE, repo = repo)),
    "R/a.R"
  )
})

test_that("git.diff() and git.history() take paths relative to where you are", {
  repo <- local_repo()
  write_file(repo, "R/a.R", "1")
  quiet(git.commit("a", repo = repo))
  write_file(repo, "R/a.R", "2")
  withr::local_dir(file.path(repo, "R"))
  expect_equal(git.diff("a.R")$file, "R/a.R")
  expect_equal(nrow(git.history(file = "a.R")), 1)
})

test_that("a commit warns when the contents cannot be scanned for secrets", {
  repo <- local_repo()
  write_file(repo, "a.R", "1")
  testthat::local_mocked_bindings(git_available = function() FALSE)
  expect_warning(quiet(git.commit("a", repo = repo)), "not scanned")
})
