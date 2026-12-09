test_that("git.undo() takes back the last commit and keeps the work", {
  repo <- local_repo()
  before <- head_id(repo)
  write_file(repo, "oops.R", "oops <- 1")
  quiet(git.commit("Oops", repo = repo))

  withr::local_options(easygit.interactive = FALSE)
  expect_error(quiet(git.undo(repo = repo)), "needs a human")

  local_answers("n")
  expect_error(quiet(git.undo(repo = repo)), "Canceled")
  expect_false(identical(head_id(repo), before))

  local_answers("y")
  msgs <- all_messages({
    res <- git.undo(repo = repo)
  })
  expect_true(res)
  expect_match(msgs, "Undone")
  expect_equal(head_id(repo), before)
  expect_true(file.exists(file.path(repo, "oops.R")))
  st <- gert::git_status(repo = repo)
  expect_equal(st$file, "oops.R")
  expect_true(st$staged)
})

test_that("undoing a merge can itself be undone", {
  d <- local_diverged()
  quiet(git.pull(merge = TRUE, repo = d$repo))
  merged <- head_id(d$repo)
  quiet(git.undo(confirm = FALSE, repo = d$repo))
  expect_false(identical(head_id(d$repo), merged))
  quiet(git.undo(confirm = FALSE, repo = d$repo))
  expect_equal(head_id(d$repo), merged)
  expect_true(file.exists(file.path(d$repo, "theirs.R")))
})

test_that("after undoing a commit, committing again puts it back", {
  repo <- local_repo()
  write_file(repo, "a.R")
  quiet(git.commit("Add a", repo = repo))
  quiet(git.undo(confirm = FALSE, repo = repo))
  quiet(git.commit("Add a, take two", repo = repo))
  expect_equal(
    git.history(n = 2, repo = repo)$message,
    c("Add a, take two", "Start the practice project")
  )
})

test_that("git.undo() has nothing to undo at the very start, and explains a branch switch", {
  repo <- local_repo()
  expect_match(
    all_messages({
      res <- git.undo(repo = repo)
    }),
    "Nothing to undo"
  )
  expect_false(res)

  quiet(git.branch_new("feature", repo = repo))
  msgs <- all_messages({
    res <- git.undo(repo = repo)
  })
  expect_false(res)
  expect_match(msgs, "switching branches")
  expect_match(msgs, "git.switch")
})

test_that("git.undo() will not take back a commit that is already pushed", {
  repo <- local_repo(remote = TRUE)
  write_file(repo, "shared.R")
  quiet(git.commit_push("Shared work", repo = repo))
  before <- head_id(repo)
  err <- expect_error(
    quiet(git.undo(confirm = FALSE, repo = repo)),
    "already on the remote"
  )
  expect_match(conditionMessage(err), "git.revert")
  expect_equal(head_id(repo), before)
})

test_that("git.undo() takes back a merge, and the commits it brought in stay on the remote", {
  d <- local_diverged()
  before <- head_id(d$repo)
  quiet(git.pull(merge = TRUE, repo = d$repo))
  expect_equal(n_parents(d$repo), 2L)
  expect_true(file.exists(file.path(d$repo, "theirs.R")))

  expect_true(quiet(git.undo(confirm = FALSE, repo = d$repo)))
  expect_equal(head_id(d$repo), before)
  expect_false(file.exists(file.path(d$repo, "theirs.R")))
  expect_true(file.exists(file.path(d$repo, "mine.R")))
  expect_equal(unname(ahead_behind(d$repo)), c(1L, 1L))
})

test_that("git.undo() takes back a rebase", {
  d <- local_diverged()
  before <- head_id(d$repo)
  quiet(git.pull(rebase = TRUE, confirm = FALSE, repo = d$repo))
  expect_false(identical(head_id(d$repo), before))

  expect_true(quiet(git.undo(confirm = FALSE, repo = d$repo)))
  expect_equal(head_id(d$repo), before)
  expect_equal(unname(ahead_behind(d$repo)), c(1L, 1L))
})

test_that("git.undo() takes back a rebase that stopped on conflicts and was finished", {
  skip_if_not(git_available())
  d <- local_diverged(conflict = TRUE)
  before <- head_id(d$repo)
  quiet(git.pull(rebase = TRUE, confirm = FALSE, repo = d$repo))
  write_file(d$repo, "README.md", "combined")
  quiet(git.add("README.md", repo = d$repo))
  quiet(git.continue(repo = d$repo))
  expect_false(identical(head_id(d$repo), before))

  expect_true(quiet(git.undo(confirm = FALSE, repo = d$repo)))
  expect_equal(head_id(d$repo), before)
})

test_that("git.undo() takes back a pull that fast-forwarded", {
  repo <- local_repo(remote = TRUE)
  other <- local_clone(repo)
  write_file(other, "theirs.R")
  quiet(git.commit_push("Their work", repo = other))
  before <- head_id(repo)
  quiet(git.pull(repo = repo))
  expect_true(file.exists(file.path(repo, "theirs.R")))
  expect_true(quiet(git.undo(confirm = FALSE, repo = repo)))
  expect_equal(head_id(repo), before)
  expect_false(file.exists(file.path(repo, "theirs.R")))
})

test_that("git.undo() protects uncommitted edits and half-finished merges", {
  d <- local_diverged()
  quiet(git.pull(merge = TRUE, repo = d$repo))
  write_file(d$repo, "mine.R", "unsaved edits")
  err <- expect_error(
    quiet(git.undo(confirm = FALSE, repo = d$repo)),
    "uncommitted changes"
  )
  expect_equal(readLines(file.path(d$repo, "mine.R")), "unsaved edits")

  d2 <- local_diverged(conflict = TRUE)
  quiet(git.pull(merge = TRUE, repo = d2$repo))
  expect_error(quiet(git.undo(confirm = FALSE, repo = d2$repo)), "half done")
})

test_that("git.revert() adds a commit that cancels an earlier one", {
  repo <- local_repo(remote = TRUE)
  write_file(repo, "mistake.R")
  quiet(git.commit_push("A mistake", repo = repo))
  write_file(repo, "fine.R")
  quiet(git.commit_push("Fine work", repo = repo))
  mistake <- git.history(n = 2, repo = repo)$commit[2]

  withr::local_options(easygit.interactive = FALSE)
  expect_error(quiet(git.revert(mistake, repo = repo)), "needs a human")
  local_answers("y")
  msgs <- all_messages({
    res <- git.revert(mistake, repo = repo)
  })
  expect_true(res)
  expect_match(msgs, "git.push")
  expect_false(file.exists(file.path(repo, "mistake.R")))
  expect_true(file.exists(file.path(repo, "fine.R")))
  expect_match(git.history(n = 1, repo = repo)$message, "Revert")
  expect_true(quiet(git.push(repo = repo))) # revert is shareable
})

test_that("git.revert() validates its input", {
  repo <- local_repo()
  expect_error(
    git.revert("not-a-commit", confirm = FALSE, repo = repo),
    "not a commit"
  )
  first <- git.history(n = 1, repo = repo)$commit
  expect_error(
    git.revert(first, confirm = FALSE, repo = repo),
    "very first commit"
  )

  d <- local_diverged()
  quiet(git.pull(merge = TRUE, repo = d$repo))
  expect_error(
    git.revert("HEAD", confirm = FALSE, repo = d$repo),
    "merge commit"
  )
  write_file(d$repo, "mine.R", "dirty")
  expect_error(
    git.revert("HEAD~1", confirm = FALSE, repo = d$repo),
    "uncommitted changes"
  )
})

test_that("git.revert() hands over to you when later work touches the same lines", {
  skip_if_not(git_available())
  repo <- local_repo()
  write_file(repo, "data.R", "x <- 1")
  quiet(git.commit("Set x", repo = repo))
  early <- git.history(n = 1, repo = repo)$commit
  write_file(repo, "data.R", "x <- 2")
  quiet(git.commit("Change x", repo = repo))

  res <- quiet(git.revert(early, confirm = FALSE, repo = repo))
  expect_false(res)
  expect_equal(operation_in_progress(repo), "revert")
  expect_true(quiet(git.abort(confirm = FALSE, repo = repo)))
  expect_equal(readLines(file.path(repo, "data.R")), "x <- 2")
})

test_that("git.reset() moves the branch back, in three strengths", {
  repo <- local_repo()
  write_file(repo, "a.R", "a")
  quiet(git.commit("Add a", repo = repo))
  write_file(repo, "b.R", "b")
  quiet(git.commit("Add b", repo = repo))
  expect_error(git.reset(repo = repo), "where to move")
  expect_error(
    git.reset("nowhere", confirm = FALSE, repo = repo),
    "not a commit"
  )

  quiet(git.reset("HEAD~1", confirm = FALSE, repo = repo))
  expect_equal(git.history(n = 1, repo = repo)$message, "Add a")
  st <- gert::git_status(repo = repo)
  expect_equal(st$file, "b.R")
  expect_true(st$staged)

  quiet(git.commit("Add b again", repo = repo))
  quiet(git.reset("HEAD~1", mode = "mixed", confirm = FALSE, repo = repo))
  st <- gert::git_status(repo = repo)
  expect_equal(st$file, "b.R")
  expect_false(st$staged)
  expect_true(file.exists(file.path(repo, "b.R")))

  quiet(git.commit("Add b a third time", repo = repo))
  quiet(git.reset("HEAD~1", mode = "hard", confirm = FALSE, repo = repo))
  expect_false(file.exists(file.path(repo, "b.R")))
  expect_equal(nrow(gert::git_status(repo = repo)), 0L)
  expect_match(
    all_messages(git.reset("HEAD", confirm = FALSE, repo = repo)),
    "already there"
  )
})

test_that("a hard reset asks twice and says what it will lose", {
  repo <- local_repo()
  write_file(repo, "a.R")
  quiet(git.commit("Add a", repo = repo))
  before <- head_id(repo)

  withr::local_options(easygit.interactive = FALSE)
  expect_error(
    quiet(git.reset("HEAD~1", mode = "hard", repo = repo)),
    "needs a human"
  )

  local_answers("y", "nope")
  expect_error(
    quiet(git.reset("HEAD~1", mode = "hard", repo = repo)),
    "Canceled"
  )
  expect_equal(head_id(repo), before)

  local_answers("y", "I understand")
  out <- utils::capture.output({
    msgs <- all_messages(git.reset("HEAD~1", mode = "hard", repo = repo))
  })
  expect_match(paste(out, collapse = " "), "Add a")
  expect_false(identical(head_id(repo), before))
  expect_false(file.exists(file.path(repo, "a.R")))

  # a reset is not the end of the world: the reflog remembers
  expect_true(quiet(git.undo(confirm = FALSE, repo = repo)))
  expect_equal(head_id(repo), before)
})

test_that("git.reset() flags commits that are already on the remote", {
  repo <- local_repo(remote = TRUE)
  write_file(repo, "shared.R")
  quiet(git.commit_push("Shared work", repo = repo))
  local_answers("y")
  out <- utils::capture.output(quiet(git.reset(
    "HEAD~1",
    confirm = TRUE,
    repo = repo
  )))
  expect_match(paste(out, collapse = " "), "already on the remote")
})

test_that("git.reflog() lists where the branch has been", {
  repo <- local_repo()
  write_file(repo, "a.R")
  quiet(git.commit("Add a", repo = repo))
  write_file(repo, "b.R")
  quiet(git.commit("Add b", repo = repo))
  quiet(git.undo(confirm = FALSE, repo = repo))

  log <- git.reflog(repo = repo)
  expect_named(log, c("step", "commit", "when", "action", "detail"))
  expect_equal(log$step[1], 0L)
  expect_match(log$action[1], "moved the branch")
  expect_match(log$action[2], "saved a commit")
  expect_equal(log$detail[2], "Add b")
  expect_output(print(log), "HEAD@\\{0\\}")
  expect_output(print(log), "git.undo")
  expect_equal(nrow(git.reflog(n = 2, repo = repo)), 2L)
})

test_that("git.reflog() shows a rebase as one step", {
  d <- local_diverged()
  quiet(git.pull(rebase = TRUE, confirm = FALSE, repo = d$repo))
  skip_if_not(git_available())
  d2 <- local_diverged(conflict = TRUE)
  quiet(git.pull(rebase = TRUE, confirm = FALSE, repo = d2$repo))
  write_file(d2$repo, "README.md", "combined")
  quiet(git.add("README.md", repo = d2$repo))
  quiet(git.continue(repo = d2$repo))
  log <- git.reflog(repo = d2$repo)
  rebases <- log[grepl("rebase", log$action), ]
  expect_equal(nrow(rebases), 1L)
  expect_gt(rebases$step, 0L - 1L)
})

test_that("step_kind() recognises reverts, cherry-picks and the shape of unlabeled steps", {
  repo <- local_repo()
  fake <- strrep("a", 40)
  expect_equal(step_kind(repo, fake, fake, "revert: Undo it"), "revert")
  expect_equal(step_kind(repo, fake, fake, "cherry-pick: Add x"), "cherry-pick")
  # No label, ids Git cannot find: not a forward move, so a rewrite.
  expect_equal(step_kind(repo, fake, strrep("b", 40), ""), "rewrite")
})

test_that("a step with no label is a merge when the result has two parents", {
  repo <- local_repo()
  testthat::local_mocked_bindings(
    git_commit_descendant_of = function(...) FALSE,
    git_commit_info = function(...) list(parents = c("p1", "p2")),
    .package = "gert"
  )
  expect_equal(step_kind(repo, "a", "b", "pull origin"), "merge")
})

test_that("the reflog is empty when Git has not written one yet", {
  repo <- local_repo()
  log <- file.path(git_dir(repo), "logs", "HEAD")
  unlink(log)
  expect_equal(nrow(reflog_entries(repo)), 0)
  expect_equal(undo_plan(repo)$kind, "none")
  writeLines(character(), log)
  expect_equal(nrow(reflog_entries(repo)), 0)
  msgs <- all_messages({
    res <- git.reflog(repo = repo)
  })
  expect_match(msgs, "No history of branch movements")
  expect_equal(nrow(res), 0)
  expect_named(res, c("step", "commit", "when", "action", "detail"))
})

test_that("git.undo() says so when the last step changed nothing", {
  repo <- local_repo()
  write_file(repo, "a.R", "a <- 1")
  quiet(git.commit("One", repo = repo))
  head_id <- gert::git_commit_id("HEAD", repo = repo)
  testthat::local_mocked_bindings(
    undo_plan = function(root) {
      list(
        kind = "commit",
        to = head_id,
        from = head_id,
        message = "commit: One"
      )
    }
  )
  msgs <- all_messages({
    res <- git.undo(repo = repo)
  })
  expect_false(res)
  expect_match(msgs, "did not change anything")
})

test_that("git.revert() passes on a failure that is not a conflict", {
  repo <- local_repo()
  write_file(repo, "a.R", "a <- 1")
  quiet(git.commit("One", repo = repo))
  testthat::local_mocked_bindings(
    git_revert = function(...) stop("the disk is on fire"),
    .package = "gert"
  )
  expect_error(
    quiet(git.revert("HEAD", confirm = FALSE, repo = repo)),
    "disk is on fire"
  )
})

test_that("git.revert() stops cleanly on a conflict when there is no git program", {
  repo <- local_repo()
  write_file(repo, "a.R", "a <- 1")
  quiet(git.commit("One", repo = repo))
  testthat::local_mocked_bindings(
    git_revert = function(...) stop("revert caused a conflict"),
    .package = "gert"
  )
  testthat::local_mocked_bindings(git_available = function() FALSE)
  expect_error(
    quiet(git.revert("HEAD", confirm = FALSE, repo = repo)),
    "needs the .git. program"
  )
})

test_that("git.reset() will not start while another operation is half done", {
  repo <- local_repo()
  testthat::local_mocked_bindings(operation_in_progress = function(root) {
    "merge"
  })
  expect_error(git.reset("HEAD~1", confirm = FALSE, repo = repo), "half done")
})

test_that("commits_after() and is_pushed() cope with a history they cannot read", {
  repo <- local_repo()
  testthat::local_mocked_bindings(
    git_log = function(...) stop("unreadable"),
    .package = "gert"
  )
  expect_equal(nrow(commits_after(repo, "HEAD")), 0)

  testthat::local_mocked_bindings(
    git_commit_id = function(...) stop("no such ref"),
    .package = "gert"
  )
  expect_false(is_pushed(repo, list(upstream = NA_character_), "abc"))
  expect_false(is_pushed(repo, list(upstream = "origin/main"), "abc"))
})
