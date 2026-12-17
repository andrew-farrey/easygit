test_that("git.glossary() returns every entry with a meaning and a command", {
  g <- quiet_out(git.glossary())
  expect_s3_class(g, "tbl_df")
  expect_named(g, c("term", "meaning", "command"))
  expect_gt(nrow(g), 30)
  expect_false(anyDuplicated(g$term) > 0)
  expect_true(all(nzchar(g$term) & nzchar(g$meaning)))
})

test_that("the glossary covers the stash words and the words messages use", {
  g <- glossary_entries()
  words <- paste(g$term, collapse = " ")
  for (w in c("stash", "pop", "drop", "HEAD", "upstream", "fast-forward")) {
    expect_match(words, w, fixed = TRUE)
  }
})

test_that("every command the glossary points to exists", {
  g <- glossary_entries()
  fns <- sub("\\(.*$", "", g$command[nzchar(g$command)])
  expect_true(all(fns %in% getNamespaceExports("easygit")))
})

test_that("glossary text follows the house style", {
  g <- glossary_entries()
  expect_false(any(grepl("[–—]", c(g$term, g$meaning))))
  expect_false(any(grepl("\\bbehaviour|colour|favourite\\b", g$meaning)))
})

test_that("git.glossary(term) finds words ignoring case and partial matches", {
  out <- quiet_out(git.glossary("STASH"))
  expect_true(all(c("stash", "pop (stash pop)") %in% out$term))
  expect_equal(quiet_out(git.glossary("head"))$term[1], "HEAD")
  expect_match(
    paste(capture.output(git.glossary("head")), collapse = " "),
    "commit you are on"
  )
  expect_equal(nrow(quiet_out(git.glossary("upstr"))), 1)
})

test_that("git.glossary() says so when nothing matches", {
  msg <- all_messages({
    res <- git.glossary("zzzzz")
  })
  expect_match(msg, "No entry matches")
  expect_equal(nrow(res), 0)
  expect_error(git.glossary(1), "string")
})

test_that("the stash commands say what happened to the edits", {
  repo <- local_repo()
  write_file(repo, "README.md", "unfinished")
  expect_match(
    flat(all_messages(git.stash("wip", repo = repo))),
    "saved, not deleted"
  )
  expect_match(
    flat(all_messages(git.stash_list(repo = repo))),
    "1 stash on the shelf.*0 is the newest"
  )
  expect_match(
    flat(all_messages(git.stash_pop(repo = repo))),
    "no longer on the shelf"
  )
  write_file(repo, "README.md", "again")
  quiet(git.stash("two", repo = repo))
  expect_match(
    flat(all_messages(git.stash_drop(confirm = FALSE, repo = repo))),
    "gone for good"
  )
})

test_that("messages that mention HEAD~N explain it", {
  repo <- local_repo()
  err <- \(expr) flat(conditionMessage(tryCatch(expr, error = identity)))
  expect_match(
    err(git.restore("README.md", from = "nope", repo = repo)),
    "one commit before the one you are on"
  )
  expect_match(
    err(git.restore(repo = repo)),
    "two commits before the one you are on"
  )
})
