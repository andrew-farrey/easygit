test_that("git.branch() lists branches and marks the current one", {
  repo <- local_repo()
  quiet(git.branch_new("feature", repo = repo))
  b <- git.branch(repo = repo)
  expect_s3_class(b, "tbl_df")
  expect_equal(b$name[b$current], "feature")
  expect_setequal(b$name, c("main", "feature"))
  expect_output(print(b), "\\* feature")
})

test_that("git.branch_new() validates names and refuses duplicates", {
  repo <- local_repo()
  expect_error(
    git.branch_new("has space", repo = repo),
    "not a valid branch name"
  )
  expect_error(git.branch_new("", repo = repo), "Give the branch a name")
  expect_error(git.branch_new("main", repo = repo), "already exists")
  quiet(git.branch_new("ok/name-1", switch = FALSE, repo = repo))
  expect_equal(repo_info(repo)$branch, "main")
})

test_that("git.switch() moves between branches and carries edits", {
  repo <- local_repo()
  quiet(git.branch_new("feature", repo = repo))
  write_file(repo, "wip.R")
  expect_match(all_messages(git.switch("main", repo = repo)), "Switched to")
  expect_equal(repo_info(repo)$branch, "main")
  expect_match(all_messages(git.switch("main", repo = repo)), "already on")
  expect_error(git.switch("nope", repo = repo), "no branch called")
})

test_that("git.switch() downloads a remote-only branch", {
  repo <- local_repo(remote = TRUE)
  other <- local_clone(repo)
  quiet(git.branch_new("shared", repo = other))
  write_file(other, "s.R")
  quiet(git.commit_push("Shared work", repo = other))

  quiet(git.fetch(repo = repo))
  expect_true("origin/shared" %in% git.branch(remote = TRUE, repo = repo)$name)
  msgs <- all_messages(git.switch("shared", repo = repo))
  expect_match(msgs, "Downloaded")
  expect_equal(repo_info(repo)$branch, "shared")
  expect_equal(repo_info(repo)$upstream, "origin/shared")
  expect_true(file.exists(file.path(repo, "s.R")))
})

test_that("git.branch_delete() protects the current branch and unmerged work", {
  repo <- local_repo()
  quiet(git.branch_new("feature", repo = repo))
  write_file(repo, "f.R")
  quiet(git.commit("Feature work", repo = repo))
  expect_error(
    git.branch_delete("feature", confirm = FALSE, repo = repo),
    "standing on"
  )
  quiet(git.switch("main", repo = repo))

  # Unmerged: refuse, then require force plus a double confirmation
  expect_error(
    git.branch_delete("feature", confirm = FALSE, repo = repo),
    "not merged"
  )
  withr::local_options(easygit.interactive = FALSE)
  expect_error(
    quiet(git.branch_delete("feature", force = TRUE, repo = repo)),
    "needs a human"
  )
  local_answers("y", "I understand")
  quiet(git.branch_delete("feature", force = TRUE, repo = repo))
  expect_false("feature" %in% git.branch(repo = repo)$name)
  expect_error(
    git.branch_delete("feature", confirm = FALSE, repo = repo),
    "no local branch"
  )
})

test_that("deleting a merged branch needs a single yes", {
  repo <- local_repo()
  quiet(git.branch_new("done", repo = repo))
  write_file(repo, "d.R")
  quiet(git.commit("Done", repo = repo))
  quiet(git.switch("main", repo = repo))
  quiet(git.merge("done", repo = repo))

  local_answers("n")
  expect_error(quiet(git.branch_delete("done", repo = repo)), "Canceled")
  local_answers("y")
  quiet(git.branch_delete("done", repo = repo))
  expect_false("done" %in% git.branch(repo = repo)$name)
})

test_that("git.merge() fast-forwards and previews incoming commits", {
  repo <- local_repo()
  quiet(git.branch_new("feature", repo = repo))
  write_file(repo, "f.R")
  quiet(git.commit("Add f", repo = repo))
  quiet(git.switch("main", repo = repo))

  msgs <- all_messages({
    res <- git.merge("feature", repo = repo)
  })
  expect_true(res)
  expect_match(msgs, "1 new commit")
  expect_match(msgs, "fast-forward")
  expect_true(file.exists(file.path(repo, "f.R")))
  expect_match(
    all_messages(git.merge("feature", repo = repo)),
    "Already up to date"
  )
})

test_that("git.merge() makes a merge commit when histories diverge", {
  repo <- local_repo()
  quiet(git.branch_new("feature", repo = repo))
  write_file(repo, "f.R")
  quiet(git.commit("Add f", repo = repo))
  quiet(git.switch("main", repo = repo))
  write_file(repo, "m.R")
  quiet(git.commit("Add m", repo = repo))

  expect_match(
    all_messages({
      res <- git.merge("feature", repo = repo)
    }),
    "merge commit"
  )
  expect_true(res)
  expect_true(all(file.exists(file.path(repo, c("f.R", "m.R")))))
  expect_true(git.history(n = 1, repo = repo)$merge)
})

test_that("git.merge() refuses risky starting points", {
  repo <- local_repo()
  quiet(git.branch_new("feature", repo = repo))
  quiet(git.switch("main", repo = repo))
  expect_error(git.merge("main", repo = repo), "into itself")
  expect_error(git.merge(repo = repo), "Say which branch")
  expect_error(quiet(git.merge("ghost", repo = repo)))
  write_file(repo, "README.md", "dirty")
  expect_error(git.merge("feature", repo = repo), "uncommitted changes")
})

test_that("conflicts are reported, never resolved, and can be aborted", {
  repo <- local_repo()
  quiet(git.branch_new("feature", repo = repo))
  write_file(repo, "README.md", "feature version")
  quiet(git.commit("Feature edit", repo = repo))
  quiet(git.switch("main", repo = repo))
  write_file(repo, "README.md", "main version")
  quiet(git.commit("Main edit", repo = repo))

  msgs <- all_messages({
    res <- git.merge("feature", repo = repo)
  })
  expect_false(res)
  expect_match(msgs, "conflicts in 1 file")
  expect_match(msgs, "git.abort")
  expect_match(msgs, "git.continue")
  expect_equal(quiet(git.conflicts(repo = repo))$our, "README.md")

  withr::local_options(easygit.interactive = FALSE)
  expect_error(git.merge_abort(repo = repo), "needs a human")
  quiet(git.merge_abort(confirm = FALSE, repo = repo))
  expect_equal(nrow(quiet(git.conflicts(repo = repo))), 0)
  expect_equal(readLines(file.path(repo, "README.md")), "main version")
  expect_match(
    all_messages(git.merge_abort(repo = repo)),
    "No merge is in progress"
  )
})

test_that("git.rebase() replays local commits and asks first", {
  repo <- local_repo()
  quiet(git.branch_new("feature", repo = repo))
  write_file(repo, "f.R")
  quiet(git.commit("Feature work", repo = repo))
  quiet(git.switch("main", repo = repo))
  write_file(repo, "m.R")
  quiet(git.commit("Main work", repo = repo))
  quiet(git.switch("feature", repo = repo))

  withr::local_options(easygit.interactive = FALSE)
  expect_error(quiet(git.rebase("main", repo = repo)), "needs a human")

  local_answers("n")
  expect_error(quiet(git.rebase("main", repo = repo)), "Canceled")

  local_answers("y")
  n <- quiet(git.rebase("main", repo = repo))
  expect_equal(n, 1L)
  expect_equal(
    git.history(n = 2, repo = repo)$message,
    c("Feature work", "Main work")
  )
  expect_equal(quiet(git.rebase("main", confirm = FALSE, repo = repo)), 0L)
})

test_that("git.rebase() needs a target and a clean folder", {
  repo <- local_repo()
  expect_error(git.rebase(repo = repo), "Rebase onto what")
  write_file(repo, "README.md", "dirty")
  expect_error(git.rebase("main", repo = repo), "uncommitted changes")
})

test_that("git.stash() shelves and restores uncommitted work", {
  repo <- local_repo()
  write_file(repo, "README.md", "unfinished")
  expect_match(all_messages(git.stash("wip", repo = repo)), "Shelved")
  expect_equal(nrow(git.status(repo = repo)), 0)
  s <- quiet(git.stash_list(repo = repo))
  expect_equal(nrow(s), 1)
  expect_match(s$message, "wip")

  expect_match(
    all_messages(git.stash_pop(repo = repo)),
    "Brought your stashed changes back"
  )
  expect_equal(readLines(file.path(repo, "README.md")), "unfinished")
  expect_equal(nrow(quiet(git.stash_list(repo = repo))), 0)
})

test_that("git.stash() handles clean folders and untracked files", {
  repo <- local_repo()
  expect_match(
    all_messages({
      res <- git.stash(repo = repo)
    }),
    "Nothing to stash"
  )
  expect_false(res)
  write_file(repo, "new.R")
  expect_match(all_messages(git.stash(repo = repo)), "Nothing to stash")
  quiet(git.stash(untracked = TRUE, repo = repo))
  expect_false(file.exists(file.path(repo, "new.R")))
  quiet(git.stash_pop(repo = repo))
  expect_true(file.exists(file.path(repo, "new.R")))
  expect_match(all_messages(git.stash_pop(repo = repo)), "empty")
})

test_that("git.stash_drop() confirms before discarding", {
  repo <- local_repo()
  write_file(repo, "README.md", "unfinished")
  quiet(git.stash("wip", repo = repo))
  withr::local_options(easygit.interactive = FALSE)
  expect_error(git.stash_drop(repo = repo), "needs a human")
  quiet(git.stash_drop(confirm = FALSE, repo = repo))
  expect_equal(nrow(quiet(git.stash_list(repo = repo))), 0)
  expect_match(all_messages(git.stash_drop(repo = repo)), "empty")
})
