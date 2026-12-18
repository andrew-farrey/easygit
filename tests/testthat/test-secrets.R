# Fake credentials are assembled at run time so this file itself never contains
# a string that looks like a real token (to easygit's own scan, to GitHub's
# push protection, or to anyone grepping the repository).
fake <- list(
  github = paste0("gh", "p_", strrep("a1", 18)),
  github_pat = paste0("github", "_pat_", strrep("Ab1_", 8)),
  gitlab = paste0("gl", "pat-", strrep("x9", 10)),
  aws = paste0("AK", "IA", strrep("Q7", 8)),
  slack = paste0("xo", "xb-", strrep("1234", 4)),
  openai = paste0("s", "k-", strrep("Zz9", 12)),
  google = paste0("AI", "za", strrep("b2", 18)),
  stripe = paste0("s", "k_live_", strrep("A1", 12)),
  key_header = paste0("-----BEGIN ", "RSA PRIVATE KEY-----")
)

stage_by_hand <- function(repo, name, lines) {
  write_file(repo, name, lines)
  gert::git_add(name, repo = repo)
  invisible(name)
}

test_that("the scan finds each kind of credential, by file and line, without the value", {
  repo <- local_repo()
  lines <- c(
    "# analysis",
    paste0("gh <- \"", fake$github, "\""),
    paste0("pat <- \"", fake$github_pat, "\""),
    paste0("gl <- \"", fake$gitlab, "\""),
    paste0("aws <- \"", fake$aws, "\""),
    paste0("slack <- \"", fake$slack, "\""),
    paste0("ai <- \"", fake$openai, "\""),
    paste0("g <- \"", fake$google, "\""),
    paste0("pay <- \"", fake$stripe, "\""),
    fake$key_header
  )
  stage_by_hand(repo, "analysis.R", lines)
  found <- scan_staged(repo)
  expect_equal(found$file, rep("analysis.R", 9))
  expect_equal(found$line, 2:10)
  expect_false(anyNA(found$kind))
  # Whatever else the scan returns, it never carries the secret itself.
  everything <- paste(unlist(found), collapse = " ")
  for (value in unlist(fake)) {
    expect_false(grepl(value, everything, fixed = TRUE))
  }
})

test_that("passwords and tokens assigned a literal value are found", {
  repo <- local_repo()
  stage_by_hand(
    repo,
    "db.R",
    c(
      "db_password <- \"hunter2hunter2\"",
      "Sys.setenv(SQL_PW = \"correct-horse-9\")",
      "api_key = 'abcd1234efgh5678'",
      "con <- dbConnect(url = \"postgres://admin:s3cretPass@db.example.org/x\")"
    )
  )
  found <- scan_staged(repo)
  expect_equal(found$line, 1:4)
})

test_that("a settings-file line with a real-looking value is found", {
  repo <- local_repo()
  stage_by_hand(repo, "settings.txt", c("GITHUB_PAT=abcdef123456", "OK=1"))
  expect_equal(scan_staged(repo)$line, 1L)
})

test_that("placeholders, empty values and environment lookups are not flagged", {
  repo <- local_repo()
  stage_by_hand(
    repo,
    "clean.R",
    c(
      "token <- Sys.getenv(\"GITHUB_PAT\")",
      "password = Sys.getenv(\"DB_PW\")",
      "api_key <- \"<your key here>\"",
      "token <- \"your-token-goes-here\"",
      "secret <- \"xxxxxxxxxxxx\"",
      "token_file <- \"tokens.csv\"",
      "password <- \"password\"",
      "GITHUB_PAT=",
      "url <- \"https://user:password@host.example.org\"",
      "x <- 1"
    )
  )
  expect_equal(nrow(scan_staged(repo)), 0)
})

test_that("only lines being added are scanned, so old history is not nagged about", {
  repo <- local_repo()
  stage_by_hand(repo, "a.R", c(paste0("x <- \"", fake$github, "\""), "y <- 1"))
  quiet(git.commit("Old", allow_risky = TRUE, repo = repo))
  write_file(repo, "a.R", c(paste0("x <- \"", fake$github, "\""), "y <- 2"))
  gert::git_add("a.R", repo = repo)
  expect_equal(nrow(scan_staged(repo)), 0)
})

test_that("a hand-staged file with a secret-store name is caught", {
  repo <- local_repo()
  stage_by_hand(repo, ".Renviron", "X=1")
  found <- scan_staged(repo)
  expect_equal(found$file, ".Renviron")
  expect_equal(found$line, NA_integer_)
})

test_that("git.commit() refuses, says where, and leaves nothing staged by itself", {
  repo <- local_repo()
  write_file(
    repo,
    "analysis.R",
    c("x <- 1", paste0("t <- \"", fake$github, "\""))
  )
  write_file(repo, "ok.R", "y <- 2")
  before <- gert::git_commit_id("HEAD", repo = repo)
  err <- expect_error(
    suppressMessages(git.commit("Add analysis", repo = repo)),
    "analysis.R"
  )
  expect_false(grepl(fake$github, conditionMessage(err), fixed = TRUE))
  expect_match(conditionMessage(err), "line 2", fixed = TRUE)
  expect_match(conditionMessage(err), "Nothing was committed", fixed = TRUE)
  expect_equal(gert::git_commit_id("HEAD", repo = repo), before)
  # What easygit staged for this attempt is put back, so removing the secret
  # and trying again commits the fixed file, not a stale staged copy.
  expect_equal(nrow(gert::git_status(staged = TRUE, repo = repo)), 0)

  write_file(repo, "analysis.R", c("x <- 1", "t <- Sys.getenv(\"GITHUB_PAT\")"))
  res <- quiet(git.commit("Add analysis", repo = repo))
  expect_setequal(res$files, c("analysis.R", "ok.R"))
})

test_that("files staged by hand stay staged when the scan refuses", {
  repo <- local_repo()
  stage_by_hand(repo, "a.R", paste0("t <- \"", fake$github, "\""))
  expect_error(
    suppressMessages(git.commit("Add", repo = repo)),
    "Nothing was committed"
  )
  expect_equal(
    gert::git_status(staged = TRUE, repo = repo)$file,
    "a.R"
  )
})

test_that("allow_risky = TRUE skips the scan", {
  repo <- local_repo()
  write_file(repo, "a.R", paste0("t <- \"", fake$github, "\""))
  res <- quiet(git.commit("On purpose", allow_risky = TRUE, repo = repo))
  expect_equal(res$files, "a.R")
})

test_that("at the console, a person can look and decide", {
  repo <- local_repo()
  write_file(repo, "a.R", paste0("t <- \"", fake$github, "\""))
  before <- gert::git_commit_id("HEAD", repo = repo)
  local_answers("n")
  expect_error(
    suppressMessages(git.commit("Add", repo = repo)),
    "Canceled"
  )
  expect_equal(gert::git_commit_id("HEAD", repo = repo), before)
  expect_equal(nrow(gert::git_status(staged = TRUE, repo = repo)), 0)

  local_answers("y")
  res <- quiet(git.commit("Add", repo = repo))
  expect_equal(res$files, "a.R")
})

test_that("the warning explains the risk and never prints the secret", {
  repo <- local_repo()
  write_file(repo, "a.R", paste0("t <- \"", fake$github, "\""))
  local_answers("n")
  out <- paste(
    cli::ansi_strip(testthat::capture_messages(
      try(git.commit("Add", repo = repo), silent = TRUE)
    )),
    collapse = " "
  )
  out <- gsub("\\s+", " ", out)
  expect_match(out, "a.R", fixed = TRUE)
  expect_match(out, "GitHub token", fixed = TRUE)
  expect_match(out, "remembers", fixed = TRUE)
  expect_false(grepl(fake$github, out, fixed = TRUE))
})

test_that("git.commit_push() stops before pushing", {
  repo <- local_repo(remote = TRUE)
  write_file(repo, "a.R", paste0("t <- \"", fake$github, "\""))
  expect_error(
    suppressMessages(git.commit_push("Add", repo = repo)),
    "Nothing was committed"
  )
})

test_that("git.amend() scans the edits it folds in", {
  repo <- local_repo()
  write_file(repo, "a.R", "x <- 1")
  quiet(git.commit("First", repo = repo))
  write_file(repo, "a.R", c("x <- 1", paste0("t <- \"", fake$github, "\"")))
  expect_error(
    suppressMessages(git.amend(confirm = FALSE, repo = repo)),
    "Nothing was amended"
  )
  expect_equal(nrow(gert::git_status(staged = TRUE, repo = repo)), 0)
})

test_that("the scan reads the staged copy, not the file on disk", {
  repo <- local_repo()
  stage_by_hand(repo, "a.R", paste0("t <- \"", fake$github, "\""))
  write_file(repo, "a.R", "t <- 1") # fixed on disk, but not re-staged
  expect_equal(scan_staged(repo)$file, "a.R")
})
