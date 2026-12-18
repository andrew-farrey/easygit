test_that("git.commit() needs a real message", {
  repo <- local_repo()
  expect_error(git.commit(repo = repo), "needs a message")
  expect_error(git.commit("", repo = repo), "needs a message")
  expect_error(git.commit("   ", repo = repo), "needs a message")
  expect_error(git.commit(c("a", "b"), repo = repo), "needs a message")
  expect_error(git.commit(NA_character_, repo = repo), "needs a message")
})

test_that("git.commit() saves everything that changed and says it is local", {
  repo <- local_repo(remote = TRUE)
  write_file(repo, "README.md", "edited")
  write_file(repo, "new.R", "x <- 1")

  msgs <- all_messages({
    res <- git.commit("Edit and add", repo = repo)
  })
  expect_match(msgs, "Committed")
  expect_match(msgs, "Saved locally only")
  expect_s3_class(res, "easygit_commit")
  expect_setequal(res$files, c("README.md", "new.R"))
  expect_equal(nrow(git.status(repo = repo)), 0)
  expect_equal(git.history(n = 1, repo = repo)$message, "Edit and add")
  expect_output(print(res), "Edit and add")
})

test_that("git.commit() on a repo with no remote says so", {
  repo <- local_repo()
  write_file(repo, "a.R")
  expect_match(all_messages(git.commit("Add a", repo = repo)), "no remote")
})

test_that("git.commit() with nothing to commit does nothing", {
  repo <- local_repo()
  msgs <- all_messages({
    res <- git.commit("Nothing", repo = repo)
  })
  expect_null(res)
  expect_match(msgs, "Nothing to commit")
})

test_that("git.commit() commits deletions", {
  repo <- local_repo()
  unlink(file.path(repo, "README.md"))
  quiet(git.commit("Remove readme", repo = repo))
  expect_false(file.exists(file.path(repo, "README.md")))
  expect_equal(nrow(git.status(repo = repo)), 0)
})

test_that("git.commit() never auto-stages secret-looking files", {
  repo <- local_repo()
  write_file(repo, ".Renviron", "TOKEN=abc")
  write_file(repo, "analysis.R", "x <- 1")

  expect_warning(
    {
      res <- suppressMessages(git.commit("Add analysis", repo = repo))
    },
    "like secrets"
  )
  expect_equal(res$files, "analysis.R")
  # The secret is still untracked, not committed
  st <- git.status(repo = repo)
  expect_equal(st$file, ".Renviron")
  expect_equal(st$status, "new")
})

test_that("secrets hidden inside a brand-new folder are caught too", {
  repo <- local_repo()
  write_file(repo, "config/settings.yml", "ok: true")
  write_file(repo, "config/.Renviron", "TOKEN=abc")
  write_file(repo, "config/deep/api_token.txt", "abc")

  expect_warning(
    {
      res <- suppressMessages(git.commit("Add config", repo = repo))
    },
    "like secrets"
  )
  expect_equal(res$files, "config/settings.yml")
  tracked <- gert::git_ls(repo = repo)$path
  expect_false(any(grepl("Renviron|api_token", tracked)))

  # Naming the folder does not smuggle them in either
  repo2 <- local_repo()
  write_file(repo2, "config/settings.yml", "ok: true")
  write_file(repo2, "config/.env", "TOKEN=abc")
  expect_warning(
    {
      res2 <- suppressMessages(git.commit(
        "Add config",
        files = "config",
        repo = repo2
      ))
    },
    "like secrets"
  )
  expect_equal(res2$files, "config/settings.yml")
})

test_that("ignored files inside new folders are not committed", {
  repo <- local_repo()
  write_file(repo, ".gitignore", "*.log")
  write_file(repo, "logs/run.log", "noise")
  write_file(repo, "logs/notes.txt", "keep")
  res <- quiet(git.commit("Add logs", repo = repo))
  expect_setequal(res$files, c(".gitignore", "logs/notes.txt"))
})

test_that("naming a secret explicitly is refused unless allow_risky = TRUE", {
  repo <- local_repo()
  write_file(repo, ".Renviron", "TOKEN=abc")
  expect_error(
    git.commit("Oops", files = ".Renviron", repo = repo),
    "look like secrets"
  )
  expect_error(git.add(".Renviron", repo = repo), "look like secrets")
  expect_equal(nrow(gert::git_status(staged = TRUE, repo = repo)), 0)

  res <- quiet(git.commit(
    "On purpose",
    files = ".Renviron",
    allow_risky = TRUE,
    repo = repo
  ))
  expect_equal(res$files, ".Renviron")
})

test_that("git.commit() with `files` commits only those files", {
  repo <- local_repo()
  write_file(repo, "a.R")
  write_file(repo, "b.R")
  write_file(repo, "dir/c.R")
  res <- quiet(git.commit(
    "Just a and dir",
    files = c("a.R", "dir"),
    repo = repo
  ))
  expect_setequal(res$files, c("a.R", "dir/c.R"))
  expect_equal(git.status(repo = repo)$file, "b.R")
  expect_warning(
    quiet(git.commit("Missing", files = "does-not-exist.R", repo = repo)),
    "Nothing to stage"
  )
})

test_that("by default, files you staged earlier come along and you are told", {
  repo <- local_staged_a_edited_b()
  msgs <- all_messages({
    res <- git.commit("Fix b", files = "b.R", repo = repo)
  })
  expect_setequal(res$files, c("a.R", "b.R"))
  expect_match(flat(msgs), "Also committed 1 file you had staged earlier")
  expect_match(flat(msgs), "a.R", fixed = TRUE)
  expect_match(flat(msgs), "files_only = TRUE", fixed = TRUE)
  expect_match(flat(msgs), "options(easygit.files_only = TRUE)", fixed = TRUE)
})

test_that("files_only = TRUE refuses and leaves everything untouched", {
  repo <- local_staged_a_edited_b()
  before <- repo_snapshot(repo)
  err <- expect_error(
    quiet(git.commit("Fix b", files = "b.R", files_only = TRUE, repo = repo)),
    "outside"
  )
  msg <- flat(conditionMessage(err))
  expect_match(msg, "a.R", fixed = TRUE)
  expect_match(msg, "git.unstage", fixed = TRUE)
  expect_match(msg, "files_only = FALSE", fixed = TRUE)
  expect_identical(repo_snapshot(repo), before)
})

test_that("the easygit.files_only option does the same, and the argument wins", {
  repo <- local_staged_a_edited_b()
  withr::local_options(easygit.files_only = TRUE)
  before <- repo_snapshot(repo)
  expect_error(
    quiet(git.commit("Fix b", files = "b.R", repo = repo)),
    "outside"
  )
  expect_identical(repo_snapshot(repo), before)

  res <- quiet(git.commit(
    "Fix b",
    files = "b.R",
    files_only = FALSE,
    repo = repo
  ))
  expect_setequal(res$files, c("a.R", "b.R"))
})

test_that("files_only = TRUE is fine when everything staged was named", {
  repo <- local_staged_a_edited_b()
  msgs <- all_messages({
    res <- git.commit(
      "Both",
      files = c("a.R", "b.R"),
      files_only = TRUE,
      repo = repo
    )
  })
  expect_setequal(res$files, c("a.R", "b.R"))
  expect_no_match(msgs, "Also committed")

  repo2 <- local_staged_a_edited_b()
  res2 <- quiet(git.commit(
    "Just a",
    files = "a.R",
    files_only = TRUE,
    repo = repo2
  ))
  expect_equal(res2$files, "a.R")
  expect_equal(git.status(repo = repo2)$file, "b.R")
})

test_that("files_only counts folders by what is inside them", {
  repo <- local_repo()
  write_file(repo, "dir/c.R")
  write_file(repo, "other.R")
  quiet(git.add(c("dir/c.R", "other.R"), repo = repo))
  before <- repo_snapshot(repo)
  expect_error(
    quiet(git.commit("Dir", files = "dir", files_only = TRUE, repo = repo)),
    "other.R"
  )
  expect_identical(repo_snapshot(repo), before)

  res <- quiet(git.commit(
    "Dir and other",
    files = c("dir", "other.R"),
    files_only = TRUE,
    repo = repo
  ))
  expect_setequal(res$files, c("dir/c.R", "other.R"))
})

test_that("a file that is already staged is not reported as missing", {
  repo <- local_staged_a_edited_b()
  expect_no_warning(
    res <- quiet(git.commit("Just a", files = "a.R", repo = repo))
  )
  expect_equal(res$files, "a.R")
})

test_that("a selection that matches nothing never commits other staged work", {
  repo <- local_staged_a_edited_b()
  before <- repo_snapshot(repo)
  msgs <- all_messages(
    expect_warning(
      res <- git.commit("Typo", files = "missing.R", repo = repo),
      "Nothing to stage"
    )
  )
  expect_null(res)
  expect_match(flat(msgs), "Nothing to commit for the files you named")
  expect_match(flat(msgs), "a.R", fixed = TRUE)
  expect_identical(repo_snapshot(repo), before)
})

test_that("with files_only, a selection that matches nothing is refused too", {
  repo <- local_staged_a_edited_b()
  before <- repo_snapshot(repo)
  expect_error(
    quiet(git.commit(
      "Typo",
      files = "missing.R",
      files_only = TRUE,
      repo = repo
    )),
    "outside"
  )
  expect_identical(repo_snapshot(repo), before)
})

test_that("files_only must be TRUE or FALSE", {
  repo <- local_staged_a_edited_b()
  expect_error(
    git.commit("x", files = "b.R", files_only = "yes", repo = repo),
    "files_only"
  )
  expect_error(
    git.commit_push("x", files = "b.R", files_only = NA, repo = repo),
    "files_only"
  )
})

test_that("git.commit_push() refuses before committing or pushing", {
  repo <- local_repo(remote = TRUE)
  write_file(repo, "a.R", "a <- 1")
  write_file(repo, "b.R", "b <- 1")
  quiet_out(quiet(git.commit_push("Add a and b", repo = repo)))
  write_file(repo, "a.R", "a <- 2")
  quiet(git.add("a.R", repo = repo))
  write_file(repo, "b.R", "b <- 2")
  before <- repo_snapshot(repo)
  expect_error(
    quiet(git.commit_push(
      "Fix b",
      files = "b.R",
      files_only = TRUE,
      repo = repo
    )),
    "outside"
  )
  expect_identical(repo_snapshot(repo), before)
  expect_equal(unname(ahead_behind(repo)["ahead"]), 0L)

  res <- quiet_out(quiet(git.commit_push("Fix b", files = "b.R", repo = repo)))
  expect_setequal(res$files, c("a.R", "b.R"))
})

test_that("git.stage() stages files, and git.add() is the same command", {
  repo <- local_repo()
  write_file(repo, "a.R")
  write_file(repo, "b.R")
  expect_identical(git.add, git.stage)
  quiet(git.stage("a.R", repo = repo))
  expect_equal(gert::git_status(staged = TRUE, repo = repo)$file, "a.R")
})

test_that("already-staged files are respected unless all = TRUE", {
  repo <- local_repo()
  write_file(repo, "a.R")
  write_file(repo, "b.R")
  quiet(git.add("a.R", repo = repo))

  msgs <- all_messages({
    res <- git.commit("Only a", repo = repo)
  })
  expect_equal(res$files, "a.R")
  expect_match(msgs, "left out")
  expect_equal(git.status(repo = repo)$file, "b.R")

  write_file(repo, "c.R")
  quiet(git.add("c.R", repo = repo))
  res2 <- quiet(git.commit("Everything", all = TRUE, repo = repo))
  expect_setequal(res2$files, c("b.R", "c.R"))
})

test_that("git.unstage() removes files from the next commit but keeps edits", {
  repo <- local_repo()
  write_file(repo, "a.R")
  quiet(git.add("a.R", repo = repo))
  expect_equal(nrow(gert::git_status(staged = TRUE, repo = repo)), 1)

  quiet(git.unstage("a.R", repo = repo))
  expect_equal(nrow(gert::git_status(staged = TRUE, repo = repo)), 0)
  expect_true(file.exists(file.path(repo, "a.R")))
  expect_match(all_messages(git.unstage(repo = repo)), "Nothing staged")
})

test_that("git.commit() explains a missing identity", {
  repo <- local_repo()
  write_file(repo, "a.R")
  testthat::local_mocked_bindings(
    user_is_configured = function(...) FALSE,
    .package = "gert"
  )
  expect_error(git.commit("Add a", repo = repo), "git.identity")
})

test_that("git.identity() reads and writes repository-level settings", {
  repo <- local_repo()
  who <- quiet(git.identity(
    "Ada Lovelace",
    "ada@example.com",
    global = FALSE,
    repo = repo
  ))
  expect_equal(who$name, "Ada Lovelace")
  looked <- quiet(git.identity(repo = repo))
  expect_equal(looked$email, "ada@example.com")
  expect_error(git.identity("Only a name", repo = repo), "both")

  write_file(repo, "a.R")
  res <- quiet(git.commit("Signed", repo = repo))
  expect_equal(
    gert::git_log(max = 1, repo = repo)$author,
    "Ada Lovelace <ada@example.com>"
  )
  expect_s3_class(res, "easygit_commit")
})

test_that("git.discard() restores files after confirmation", {
  repo <- local_repo()
  write_file(repo, "README.md", "oops")

  # Unattended and unconfirmed: refuse and change nothing
  withr::local_options(easygit.interactive = FALSE)
  expect_error(git.discard("README.md", repo = repo), "needs a human")
  expect_equal(readLines(file.path(repo, "README.md")), "oops")

  # Said no
  local_answers("n")
  expect_error(quiet(git.discard("README.md", repo = repo)), "Canceled")
  expect_equal(readLines(file.path(repo, "README.md")), "oops")

  # Said yes
  local_answers("y")
  quiet(git.discard("README.md", repo = repo))
  expect_equal(nrow(git.status(repo = repo)), 0)
  expect_match(readLines(file.path(repo, "README.md"))[1], "Practice project")
})

test_that("discarding everything asks twice and spares untracked files", {
  repo <- local_repo()
  write_file(repo, "README.md", "oops")
  write_file(repo, "untracked.R", "keep me")

  local_answers("y", "nope")
  expect_error(quiet(git.discard(repo = repo)), "Canceled")
  expect_equal(readLines(file.path(repo, "README.md")), "oops")

  local_answers("y", "I understand")
  quiet(git.discard(repo = repo))
  expect_true(file.exists(file.path(repo, "untracked.R")))
  expect_equal(git.status(repo = repo)$file, "untracked.R")
})

test_that("git.discard() also restores staged edits and deleted files", {
  repo <- local_repo()
  write_file(repo, "README.md", "staged edit")
  quiet(git.add("README.md", repo = repo))
  quiet(git.discard("README.md", confirm = FALSE, repo = repo))
  expect_equal(nrow(git.status(repo = repo)), 0)

  unlink(file.path(repo, "README.md"))
  quiet(git.discard("README.md", confirm = FALSE, repo = repo))
  expect_true(file.exists(file.path(repo, "README.md")))

  expect_match(
    all_messages(git.discard(confirm = FALSE, repo = repo)),
    "No tracked changes"
  )
})

test_that("git.commit_push() commits and pushes", {
  repo <- local_repo(remote = TRUE)
  write_file(repo, "a.R")
  quiet(git.commit_push("Add a", repo = repo))
  h <- git.history(repo = repo)
  expect_true(all(h$pushed))
  expect_equal(h$message[1], "Add a")
})

test_that("git.commit_push() does not tell you to push when it is about to", {
  repo <- local_repo(remote = TRUE)
  write_file(repo, "a.R")
  msgs <- all_messages(git.commit_push("Add a", repo = repo))
  expect_match(msgs, "Committed")
  expect_match(msgs, "Pushed to")
  expect_false(grepl("Saved locally only", msgs, fixed = TRUE))
  expect_false(grepl("git.push()", msgs, fixed = TRUE))

  # A commit on its own still says where things stand
  write_file(repo, "b.R")
  expect_match(
    all_messages(git.commit("Add b", repo = repo)),
    "Saved locally only"
  )
})

test_that("git.commit_push() reports a bad message as its own error", {
  repo <- local_repo(remote = TRUE)
  err <- expect_error(git.commit_push("", repo = repo), "needs a message")
  expect_false(grepl(
    "commit_changes",
    conditionCall(err) |> deparse() |> paste(collapse = ""),
    fixed = TRUE
  ))
})

test_that("git.commit_push() keeps the commit when the push fails", {
  repo <- local_repo() # no remote
  write_file(repo, "a.R")
  expect_error(
    suppressMessages(git.commit_push("Add a", repo = repo)),
    "no remote"
  )
  expect_equal(git.history(n = 1, repo = repo)$message, "Add a")
})

test_that("unstaging in a repository with no commits uses 'rm --cached'", {
  skip_if_not(git_available())
  repo <- withr::local_tempdir()
  gert::git_init(repo)
  write_file(repo, "a.R", "a <- 1")
  gert::git_add("a.R", repo = repo)
  quiet(git.unstage("a.R", repo = repo))
  expect_equal(nrow(gert::git_status(staged = TRUE, repo = repo)), 0)
})

test_that("paths are made relative to the repository, wherever they came from", {
  root <- withr::local_tempdir()
  root <- normalizePath(root, winslash = "/")
  writeLines("x", file.path(root, "a.R"))
  outside <- withr::local_tempfile(fileext = ".txt")
  writeLines("x", outside)
  got <- rel_to_root(c(file.path(root, "a.R"), outside, "missing.R"), root)
  expect_equal(unname(got), c("a.R", outside, "missing.R"))
})

test_that("a secret staged outside easygit is not committed, but can be removed", {
  repo <- local_repo(remote = TRUE)
  write_file(repo, ".Renviron", "GITHUB_PAT=ghp_not_a_real_token")
  write_file(repo, "analysis.R", "x <- 1")
  # As if ticked in the RStudio Git pane.
  gert::git_add(c(".Renviron", "analysis.R"), repo = repo)
  before <- gert::git_commit_id("HEAD", repo = repo)

  expect_error(quiet(git.commit("Oops", repo = repo)), "password, token or key")
  expect_error(
    quiet(git.commit_push("Oops", repo = repo)),
    "password, token or key"
  )
  expect_error(
    quiet(git.commit("Oops", files = "analysis.R", repo = repo)),
    "password, token or key"
  )
  expect_equal(gert::git_commit_id("HEAD", repo = repo), before)

  quiet(git.commit("On purpose", allow_risky = TRUE, repo = repo))
  expect_true(".Renviron" %in% gert::git_ls(repo = repo)$path)

  # Taking a secret back out of the repository is always allowed.
  gert::git_rm(".Renviron", repo = repo)
  quiet(git.commit("Remove it", repo = repo))
  expect_false(".Renviron" %in% gert::git_ls(repo = repo)$path)
})

test_that("git.amend() also refuses a hand-staged secret", {
  repo <- local_repo()
  write_file(repo, "a.R", "a <- 1")
  quiet(git.commit("First", repo = repo))
  write_file(repo, "my_token.txt", "secret")
  gert::git_add("my_token.txt", repo = repo)
  expect_error(
    quiet(git.amend(confirm = FALSE, repo = repo)),
    "password, token or key"
  )
})
