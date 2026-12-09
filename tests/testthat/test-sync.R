# The most common "serious" Git snag: the remote moved on while you committed.

test_that("git.push() refuses, and explains the way out, when nobody can be asked", {
  d <- local_diverged()
  before <- head_id(d$repo)
  err <- expect_error(quiet(git.push(repo = d$repo)), "git.pull")
  expect_match(conditionMessage(err), "if_behind")
  expect_equal(head_id(d$repo), before)
  expect_error(quiet(git.push(if_behind = "stop", repo = d$repo)), "overwrite")
})

test_that("git.push(if_behind = 'merge') folds the remote's work in, then pushes", {
  d <- local_diverged()
  msgs <- all_messages({
    res <- git.push(if_behind = "merge", repo = d$repo)
  })
  expect_true(res)
  expect_match(msgs, "Pushed")
  expect_equal(n_parents(d$repo), 2L)
  expect_true(file.exists(file.path(d$repo, "theirs.R")))
  expect_true(file.exists(file.path(d$repo, "mine.R")))
  ab <- ahead_behind(d$repo)
  expect_equal(unname(ab), c(0L, 0L))

  # the collaborator sees both pieces of work after pulling
  quiet(git.pull(repo = d$other))
  expect_true(file.exists(file.path(d$other, "mine.R")))
})

test_that("git.push(if_behind = 'rebase') replays your commits and keeps history straight", {
  d <- local_diverged()
  old_id <- head_id(d$repo)
  quiet(git.push(if_behind = "rebase", confirm = FALSE, repo = d$repo))
  expect_false(identical(head_id(d$repo), old_id))
  expect_equal(n_parents(d$repo), 1L)
  expect_equal(
    git.history(n = 3, repo = d$repo)$message[1:2],
    c("My work", "Their work")
  )
  expect_equal(unname(ahead_behind(d$repo)), c(0L, 0L))
  expect_equal(
    gert::git_commit_id("origin/main", repo = d$repo),
    head_id(d$repo)
  )
})

test_that("a rebase before pushing still asks first", {
  d <- local_diverged()
  withr::local_options(easygit.interactive = FALSE)
  expect_error(
    quiet(git.push(if_behind = "rebase", repo = d$repo)),
    "needs a human"
  )
})

test_that("interactively, git.push() shows both sides and asks how to combine them", {
  d <- local_diverged()
  local_answers("2", "y")
  out <- utils::capture.output({
    msgs <- all_messages({
      res <- git.push(repo = d$repo)
    })
  })
  out <- paste(
    c(out, msgs),
    collapse = "
"
  )
  expect_true(res)
  expect_match(out, "New on origin/main")
  expect_match(out, "Their work")
  expect_match(out, "Only on your computer")
  expect_match(out, "My work")
  expect_equal(n_parents(d$repo), 1L)
  expect_equal(unname(ahead_behind(d$repo)), c(0L, 0L))
})

test_that("choosing 'wait' changes nothing, and so does cancelling", {
  d <- local_diverged()
  before <- head_id(d$repo)
  local_answers("3")
  expect_false(quiet(git.push(repo = d$repo)))
  expect_equal(head_id(d$repo), before)

  local_answers("")
  expect_error(quiet(git.push(repo = d$repo)), "Canceled")
  expect_equal(head_id(d$repo), before)
})

test_that("git.push() says so when you are only behind", {
  repo <- local_repo(remote = TRUE)
  other <- local_clone(repo)
  write_file(other, "theirs.R")
  quiet(git.commit_push("Their work", repo = other))
  expect_error(quiet(git.push(repo = repo)), "nothing new to push")
})

test_that("combining needs a tidy working folder", {
  d <- local_diverged()
  write_file(d$repo, "mine.R", "edited again, not committed")
  expect_error(
    quiet(git.push(if_behind = "merge", repo = d$repo)),
    "uncommitted changes"
  )
})

test_that("git.commit_push() hands the choice through", {
  d <- local_diverged()
  write_file(d$repo, "more.R", "more <- 1")
  quiet(git.commit_push("More work", if_behind = "merge", repo = d$repo))
  expect_equal(unname(ahead_behind(d$repo)), c(0L, 0L))
  expect_true(file.exists(file.path(d$repo, "theirs.R")))
})

test_that("a conflict while pushing pauses, then continue and push finish the job", {
  d <- local_diverged(conflict = TRUE)
  msgs <- all_messages({
    res <- git.push(if_behind = "merge", repo = d$repo)
  })
  expect_false(res)
  expect_match(msgs, "conflicts in 1 file")
  expect_match(msgs, "Your push is waiting")
  expect_equal(operation_in_progress(d$repo), "merge")
  expect_output(print(git.status(repo = d$repo)), "merge is in progress")

  # still conflicted: continue refuses and lists the file
  out <- utils::capture.output({
    msgs <- all_messages({
      res <- git.continue(repo = d$repo)
    })
  })
  expect_false(res)
  expect_match(
    paste(
      c(out, msgs),
      collapse = "
"
    ),
    "README.md"
  )
  expect_match(msgs, "unresolved conflicts")
  expect_equal(operation_in_progress(d$repo), "merge")

  write_file(d$repo, "README.md", "combined version")
  quiet(git.add("README.md", repo = d$repo))
  expect_true(quiet(git.continue(repo = d$repo)))
  expect_true(is.na(operation_in_progress(d$repo)))
  expect_equal(n_parents(d$repo), 2L)
  expect_equal(
    git.history(n = 1, repo = d$repo)$message,
    "Merged origin/main into main"
  )
  expect_equal(readLines(file.path(d$repo, "README.md")), "combined version")

  expect_true(quiet(git.push(repo = d$repo)))
  expect_equal(unname(ahead_behind(d$repo)), c(0L, 0L))
})

test_that("a conflict during a rebase can be fixed step by step", {
  skip_if_not(git_available())
  d <- local_diverged(conflict = TRUE)
  before <- head_id(d$repo)
  msgs <- all_messages({
    res <- git.push(if_behind = "rebase", confirm = FALSE, repo = d$repo)
  })
  expect_false(res)
  expect_match(msgs, "same lines")
  expect_match(msgs, "git.continue")
  expect_equal(operation_in_progress(d$repo), "rebase")
  expect_output(print(git.status(repo = d$repo)), "rebase is in progress")
  expect_equal(quiet(git.conflicts(repo = d$repo))$our, "README.md")

  # marking a file "fixed" while it still has the marker lines is caught
  quiet(git.add("README.md", repo = d$repo))
  out <- utils::capture.output({
    msgs <- all_messages({
      res <- git.continue(repo = d$repo)
    })
  })
  expect_false(res)
  expect_match(msgs, "conflict markers")
  expect_equal(operation_in_progress(d$repo), "rebase")

  write_file(d$repo, "README.md", "combined version")
  quiet(git.add("README.md", repo = d$repo))
  expect_true(quiet(git.continue(repo = d$repo)))
  expect_true(is.na(operation_in_progress(d$repo)))
  expect_equal(n_parents(d$repo), 1L)
  expect_equal(
    git.history(n = 2, repo = d$repo)$message,
    c("My work", "Their work")
  )
  expect_equal(readLines(file.path(d$repo, "README.md")), "combined version")
  expect_true(quiet(git.push(repo = d$repo)))
  expect_false(identical(head_id(d$repo), before))
})

test_that("git.abort() puts a conflicted merge or rebase back exactly as it was", {
  d <- local_diverged(conflict = TRUE)
  before <- head_id(d$repo)
  quiet(git.push(if_behind = "merge", repo = d$repo))
  expect_equal(operation_in_progress(d$repo), "merge")

  withr::local_options(easygit.interactive = FALSE)
  expect_error(git.abort(repo = d$repo), "needs a human")
  expect_true(quiet(git.abort(confirm = FALSE, repo = d$repo)))
  expect_true(is.na(operation_in_progress(d$repo)))
  expect_equal(head_id(d$repo), before)
  expect_equal(readLines(file.path(d$repo, "README.md")), "my version")
  expect_match(all_messages(git.abort(repo = d$repo)), "nothing to abort")
  expect_match(all_messages(git.continue(repo = d$repo)), "nothing to continue")

  skip_if_not(git_available())
  quiet(git.push(if_behind = "rebase", confirm = FALSE, repo = d$repo))
  expect_equal(operation_in_progress(d$repo), "rebase")
  expect_error(
    quiet(git.rebase("origin/main", repo = d$repo)),
    "already in progress"
  )
  expect_true(quiet(git.abort(confirm = FALSE, repo = d$repo)))
  expect_equal(head_id(d$repo), before)
  expect_equal(readLines(file.path(d$repo, "README.md")), "my version")
  expect_equal(gert::git_status(repo = d$repo)$file, character())
})

test_that("git.pull() asks how to combine diverged work, and takes merge or rebase", {
  d <- local_diverged()
  withr::local_options(easygit.interactive = FALSE)
  expect_error(
    git.pull(merge = TRUE, rebase = TRUE, repo = d$repo),
    "Choose one"
  )
  msgs <- all_messages({
    res <- git.pull(repo = d$repo)
  })
  expect_false(res)
  expect_match(msgs, "rebase = TRUE")

  local_answers("1")
  msgs <- all_messages({
    res <- git.pull(repo = d$repo)
  })
  expect_true(res)
  expect_match(msgs, "merged them with your 1")
  expect_equal(n_parents(d$repo), 2L)

  d2 <- local_diverged()
  expect_true(quiet(git.pull(rebase = TRUE, confirm = FALSE, repo = d2$repo)))
  expect_equal(n_parents(d2$repo), 1L)
  expect_equal(
    git.history(n = 2, repo = d2$repo)$message,
    c("My work", "Their work")
  )
})

test_that("git.pull(rebase = TRUE) behaves like a plain pull when you have nothing to replay", {
  repo <- local_repo(remote = TRUE)
  other <- local_clone(repo)
  write_file(other, "theirs.R")
  quiet(git.commit_push("Their work", repo = other))
  expect_true(quiet(git.pull(rebase = TRUE, repo = repo)))
  expect_true(file.exists(file.path(repo, "theirs.R")))
})

test_that("git.rebase() with a conflict leaves it for you to fix instead of failing", {
  skip_if_not(git_available())
  repo <- local_repo()
  quiet(git.branch_new("feature", repo = repo))
  write_file(repo, "README.md", "feature version")
  quiet(git.commit("Feature edit", repo = repo))
  quiet(git.switch("main", repo = repo))
  write_file(repo, "README.md", "main version")
  quiet(git.commit("Main edit", repo = repo))
  quiet(git.switch("feature", repo = repo))

  res <- quiet(git.rebase("main", confirm = FALSE, repo = repo))
  expect_true(is.na(res))
  expect_equal(operation_in_progress(repo), "rebase")
  write_file(repo, "README.md", "both")
  quiet(git.add("README.md", repo = repo))
  quiet(git.continue(repo = repo))
  expect_equal(
    git.history(n = 2, repo = repo)$message,
    c("Feature edit", "Main edit")
  )
})

test_that("a file edited after staging is re-staged by git.add() and flagged by git.commit()", {
  repo <- local_repo()
  write_file(repo, "notes.txt", "first")
  quiet(git.add("notes.txt", repo = repo))
  write_file(repo, "notes.txt", "first and then some")
  expect_true(
    "notes.txt" %in% full_status(repo)$file[!full_status(repo)$staged]
  )

  msgs <- all_messages(git.commit("Notes", repo = repo))
  expect_match(msgs, "changed again after you staged")
  expect_equal(readLines(file.path(repo, "notes.txt")), "first and then some")
  expect_equal(nrow(gert::git_status(repo = repo)), 1L) # the later edit is still waiting

  quiet(git.add("notes.txt", repo = repo))
  quiet(git.commit("Notes, finished", repo = repo))
  expect_equal(nrow(gert::git_status(repo = repo)), 0L)
})

test_that("git.merge(ff =) controls fast-forwarding", {
  repo <- local_repo()
  quiet(git.branch_new("feature", repo = repo))
  write_file(repo, "f.R")
  quiet(git.commit("Feature work", repo = repo))
  quiet(git.switch("main", repo = repo))

  quiet(git.merge("feature", ff = "never", repo = repo))
  expect_equal(n_parents(repo), 2L)

  quiet(git.branch_new("second", repo = repo))
  write_file(repo, "s.R")
  quiet(git.commit("Second work", repo = repo))
  quiet(git.switch("main", repo = repo))
  write_file(repo, "m.R")
  quiet(git.commit("Main work", repo = repo))
  err <- expect_error(
    quiet(git.merge("second", ff = "only", repo = repo)),
    "cannot be fast-forwarded"
  )
  expect_match(conditionMessage(err), "git.rebase")
  expect_error(git.merge("second", ff = "sometimes", repo = repo))

  quiet(git.branch_new("behind", repo = repo))
  quiet(git.switch("main", repo = repo))
  write_file(repo, "later.R")
  quiet(git.commit("Later work", repo = repo))
  quiet(git.switch("behind", repo = repo))
  quiet(git.merge("main", ff = "only", repo = repo))
  expect_equal(n_parents(repo), 1L)
  expect_equal(git.history(n = 1, repo = repo)$message, "Later work")
})

test_that("a file deleted on one side and edited on the other is reported, not a crash", {
  repo <- local_repo()
  write_file(repo, "data.R", "x <- 1")
  quiet(git.commit("Add data", repo = repo))
  quiet(git.branch_new("feature", repo = repo))
  write_file(repo, "data.R", "x <- 2")
  quiet(git.commit("Edit data", repo = repo))
  quiet(git.switch("main", repo = repo))
  unlink(file.path(repo, "data.R"))
  quiet(git.commit("Remove data", repo = repo))

  out <- utils::capture.output({
    msgs <- all_messages({
      res <- git.merge("feature", repo = repo)
    })
  })
  expect_false(res)
  expect_match(paste(c(out, msgs), collapse = " "), "data.R")
  conflicts <- quiet(git.conflicts(repo = repo))
  expect_equal(conflicts$their, "data.R")
  expect_true(is.na(conflicts$our))
  expect_equal(operation_in_progress(repo), "merge")
  expect_true(quiet(git.abort(confirm = FALSE, repo = repo)))
})
