test_that("git.push() uploads commits and then reports nothing to push", {
  repo <- local_repo(remote = TRUE)
  write_file(repo, "a.R")
  quiet(git.commit("Add a", repo = repo))
  expect_equal(attr(git.status(repo = repo), "ahead"), 1L)

  msgs <- all_messages({
    res <- git.push(repo = repo)
  })
  expect_true(res)
  expect_match(msgs, "Pushed")
  expect_equal(attr(git.status(repo = repo), "ahead"), 0L)

  msgs <- all_messages({
    res <- git.push(repo = repo)
  })
  expect_false(res)
  expect_match(msgs, "Nothing to push")
})

test_that("git.push() publishes a new branch and sets its upstream", {
  repo <- local_repo(remote = TRUE)
  quiet(git.branch_new("feature", repo = repo))
  write_file(repo, "f.R")
  quiet(git.commit("Feature", repo = repo))

  msgs <- all_messages(git.push(repo = repo))
  expect_match(msgs, "for the first time")
  expect_equal(git.status(repo = repo) |> attr("upstream"), "origin/feature")
})

test_that("git.push() explains missing commits and missing remotes", {
  empty <- tempfile("empty-")
  quiet(git.init(empty))
  withr::defer(unlink(empty, recursive = TRUE))
  expect_error(git.push(repo = empty), "no commits")

  repo <- local_repo()
  expect_error(git.push(repo = repo), "no remote")
  expect_error(git.fetch(repo = repo), "no remote")
})

test_that("git.push() refuses to overwrite work it has not seen", {
  repo <- local_repo(remote = TRUE)
  other <- local_clone(repo)
  write_file(other, "theirs.R")
  quiet(git.commit_push("Their work", repo = other))

  write_file(repo, "mine.R")
  quiet(git.commit("My work", repo = repo))
  expect_error(quiet(git.push(repo = repo)), "git.pull")
})

test_that("force pushing needs a double confirmation", {
  repo <- local_repo(remote = TRUE)
  other <- local_clone(repo)
  write_file(other, "theirs.R")
  quiet(git.commit_push("Their work", repo = other))
  write_file(repo, "mine.R")
  quiet(git.commit("My work", repo = repo))

  withr::local_options(easygit.interactive = FALSE)
  expect_error(quiet(git.push(force = TRUE, repo = repo)), "needs a human")

  local_answers("y", "wrong")
  expect_error(quiet(git.push(force = TRUE, repo = repo)), "Canceled")

  local_answers("y", "I understand")
  quiet(git.push(force = TRUE, repo = repo))
  remote_log <- gert::git_log(ref = "origin/main", repo = repo)
  expect_equal(first_line(remote_log$message[1]), "My work")
})

test_that("a force push names the server commits it would remove", {
  repo <- local_repo(remote = TRUE)
  other <- local_clone(repo)
  write_file(other, "theirs.R")
  quiet(git.commit_push("Their work", repo = other))
  write_file(repo, "mine.R")
  quiet(git.commit("My work", repo = repo))

  lease <- force_push_lease(repo, "origin", "main")
  expect_equal(nrow(lease$lost), 1L)
  details <- force_push_details(lease)
  expect_match(details[1], "1 commit on the server would be removed")
  expect_match(details[2], "Their work (Collaborator)", fixed = TRUE)
})

test_that("a force push stops if the server changed after the question", {
  repo <- local_repo(remote = TRUE)
  other <- local_clone(repo)
  write_file(other, "theirs.R")
  quiet(git.commit_push("Their work", repo = other))
  write_file(repo, "mine.R")
  quiet(git.commit("My work", repo = repo))

  lease <- force_push_lease(repo, "origin", "main")
  # A teammate pushes again while the person is reading the question.
  write_file(other, "more.R")
  quiet(git.commit_push("More of their work", repo = other))
  expect_error(
    check_force_push_lease(repo, "origin", "main", lease),
    "while you were deciding"
  )
  remote_log <- gert::git_log(ref = "main", repo = other)
  expect_equal(first_line(remote_log$message[1]), "More of their work")
})

test_that("git.pull() fast-forwards new remote commits", {
  repo <- local_repo(remote = TRUE)
  other <- local_clone(repo)
  write_file(other, "theirs.R")
  quiet(git.commit_push("Their work", repo = other))

  expect_equal(quiet(git.fetch(repo = repo)), 1L)
  expect_output(print(git.status(repo = repo)), "1 new commit")

  msgs <- all_messages({
    res <- git.pull(repo = repo)
  })
  expect_true(res)
  expect_match(msgs, "Pulled 1 new commit")
  expect_true(file.exists(file.path(repo, "theirs.R")))
  expect_match(
    all_messages({
      res <- git.pull(repo = repo)
    }),
    "Already up to date"
  )
  expect_false(res)
})

test_that("git.pull() will not merge diverged branches unless asked", {
  repo <- local_repo(remote = TRUE)
  other <- local_clone(repo)
  write_file(other, "theirs.R")
  quiet(git.commit_push("Their work", repo = other))
  write_file(repo, "mine.R")
  quiet(git.commit("My work", repo = repo))
  before <- gert::git_info(repo)$commit

  msgs <- all_messages({
    res <- git.pull(repo = repo)
  })
  expect_false(res)
  expect_match(msgs, "both moved on")
  expect_match(msgs, "merge = TRUE")
  expect_equal(gert::git_info(repo)$commit, before)
  expect_false(file.exists(file.path(repo, "theirs.R")))

  quiet(git.pull(merge = TRUE, repo = repo))
  expect_true(file.exists(file.path(repo, "theirs.R")))
  expect_true(file.exists(file.path(repo, "mine.R")))
})

test_that("git.pull(merge = TRUE) stops on conflicts and leaves them for you", {
  repo <- local_repo(remote = TRUE)
  other <- local_clone(repo)
  write_file(other, "README.md", "their version")
  quiet(git.commit_push("Their edit", repo = other))
  write_file(repo, "README.md", "my version")
  quiet(git.commit("My edit", repo = repo))

  msgs <- all_messages({
    res <- git.pull(merge = TRUE, repo = repo)
  })
  expect_false(res)
  expect_match(msgs, "conflicts")
  expect_equal(quiet(git.conflicts(repo = repo))$our, "README.md")
  quiet(git.merge_abort(confirm = FALSE, repo = repo))
  expect_equal(readLines(file.path(repo, "README.md")), "my version")
})

test_that("git.pull() protects uncommitted work and unpublished branches", {
  repo <- local_repo(remote = TRUE)
  other <- local_clone(repo)
  write_file(other, "theirs.R")
  quiet(git.commit_push("Their work", repo = other))

  write_file(repo, "README.md", "mid-edit")
  expect_error(quiet(git.pull(repo = repo)), "uncommitted changes")
  expect_equal(readLines(file.path(repo, "README.md")), "mid-edit")

  quiet(git.branch_new("local-only", repo = repo))
  expect_error(git.pull(repo = repo), "not linked to a remote branch")
})

test_that("git.remote() and git.remote_add() manage remotes", {
  repo <- local_repo()
  expect_equal(nrow(git.remote(repo = repo)), 0)
  quiet(git.remote_add("https://example.com/a/b.git", repo = repo))
  r <- git.remote(repo = repo)
  expect_equal(r$name, "origin")
  expect_equal(r$url, "https://example.com/a/b.git")
  expect_error(
    git.remote_add("https://example.com/c.git", repo = repo),
    "already exists"
  )
  expect_error(git.remote_add("", name = "up", repo = repo), "web address")
})

test_that("git.init() and git.clone() set up repositories", {
  dir <- tempfile("proj-")
  withr::defer(unlink(dir, recursive = TRUE))
  msgs <- all_messages(git.init(dir))
  expect_match(msgs, "Started a new Git repository")
  expect_equal(attr(git.status(repo = dir), "branch"), NA_character_)
  expect_match(all_messages(git.init(dir)), "already a Git repository")

  repo <- local_repo(remote = TRUE)
  url <- git.remote(repo = repo)$url
  target <- tempfile("dl-")
  withr::defer(unlink(target, recursive = TRUE))
  quiet(git.clone(url, target))
  expect_true(file.exists(file.path(target, "README.md")))
  expect_error(git.clone(url, target), "not empty")
  expect_error(git.clone("", target), "address")
})

test_that("git.sandbox() builds a usable practice repository", {
  repo <- local_repo()
  expect_true(dir.exists(file.path(repo, ".git")))
  expect_equal(nrow(git.history(repo = repo)), 1)
  expect_equal(nrow(git.remote(repo = repo)), 0)
  expect_equal(nrow(git.remote(repo = local_repo(remote = TRUE))), 1)
})

test_that("a new commit after the last check prevents a force push", {
  repo <- local_repo(remote = TRUE)
  other <- local_clone(repo)
  write_file(repo, "mine.txt")
  quiet(git.commit("My work", repo = repo))
  write_file(other, "late.txt")
  quiet(git.commit("Late work", repo = other))
  late <- gert::git_info(repo = other)$commit
  send <- push_with_lease
  testthat::local_mocked_bindings(push_with_lease = function(...) {
    quiet(git.push(repo = other))
    send(...)
  })
  local_answers("y", "I understand")
  expect_error(
    quiet(git.push(force = TRUE, repo = repo)),
    "expected branch tip"
  )
  expect_identical(server_branch_sha(repo, "origin", "main"), late)
})

test_that("an empty lease permits a first push and sets the upstream", {
  repo <- local_repo(remote = TRUE)
  quiet(git.branch_new("feature/new", repo = repo))
  quiet(git.push(force = TRUE, confirm = FALSE, repo = repo))
  expect_identical(
    server_branch_sha(repo, "origin", "feature/new"),
    gert::git_info(repo = repo)$commit
  )
  expect_identical(repo_info(repo)$upstream, "origin/feature/new")
})
