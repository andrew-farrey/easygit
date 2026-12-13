# Helpers for building synthetic repositories. Nothing here touches the network
# or the user's real Git configuration.

quiet <- function(x) suppressMessages(x)

local_repo <- function(remote = FALSE, env = parent.frame()) {
  repo <- git.sandbox(remote = remote)
  withr::defer(unlink(repo, recursive = TRUE, force = TRUE), envir = env)
  repo
}

write_file <- function(repo, name, lines = "content") {
  path <- file.path(repo, name)
  dir.create(dirname(path), showWarnings = FALSE, recursive = TRUE)
  writeLines(lines, path)
  invisible(path)
}

# A second working copy of a sandbox's remote, for simulating a collaborator.
local_clone <- function(repo, env = parent.frame()) {
  url <- git.remote(repo = repo)$url[1]
  path <- tempfile("easygit-clone-")
  quiet(git.clone(url, path))
  gert::git_config_set("user.name", "Collaborator", repo = path)
  gert::git_config_set("user.email", "collab@example.com", repo = path)
  withr::defer(unlink(path, recursive = TRUE, force = TRUE), envir = env)
  path
}

# Script the answers a person would type at confirmation prompts, and pretend
# the session is interactive.
local_answers <- function(..., env = parent.frame()) {
  state <- new.env()
  state$queue <- c(...)
  withr::local_options(easygit.interactive = TRUE, .local_envir = env)
  testthat::local_mocked_bindings(
    read_answer = function(prompt) {
      answer <- state$queue[1]
      state$queue <- state$queue[-1]
      if (is.na(answer)) {
        stop("easygit asked a question the test did not expect: ", prompt)
      }
      answer
    },
    .env = env
  )
  invisible(NULL)
}

all_messages <- function(expr) {
  paste(testthat::capture_messages(expr), collapse = "")
}

# A repository and its collaborator's clone that have DIVERGED: the collaborator
# pushed one commit, and the repository has one local commit not pushed. With
# `conflict = TRUE` both sides edited README.md, so combining them conflicts.
local_diverged <- function(conflict = FALSE, env = parent.frame()) {
  repo <- local_repo(remote = TRUE, env = env)
  other <- local_clone(repo, env = env)
  if (conflict) {
    write_file(other, "README.md", "their version")
  } else {
    write_file(other, "theirs.R", "theirs <- 1")
  }
  quiet(git.commit_push("Their work", repo = other))
  if (conflict) {
    write_file(repo, "README.md", "my version")
  } else {
    write_file(repo, "mine.R", "mine <- 1")
  }
  quiet(git.commit("My work", repo = repo))
  list(repo = repo, other = other)
}

# A pretend global Git configuration that behaves the way gert 2.5.0 does with
# libgit2: keys are listed in lowercase, whatever case they were written in,
# and the single-value getter matches the key literally. Starts with `values`.
# Nothing here can reach the real ~/.gitconfig.
local_global_config <- function(values = list(), env = parent.frame()) {
  store <- new.env()
  for (key in names(values)) {
    store[[tolower(key)]] <- values[[key]]
  }
  testthat::local_mocked_bindings(
    git_config_global = function() {
      keys <- sort(ls(store))
      tibble::tibble(
        name = keys,
        value = vapply(keys, \(k) store[[k]], character(1), USE.NAMES = FALSE),
        level = rep("global", length(keys))
      )
    },
    git_config_global_get = function(name) store[[name]],
    git_config_global_set = function(name, value) {
      store[[tolower(name)]] <- value
    },
    .package = "gert",
    .env = env
  )
  store
}

head_id <- function(repo) gert::git_commit_id("HEAD", repo = repo)

# Everything a refusal must leave alone: the commit HEAD points at, what is
# staged and what is not, and the text of every working file.
repo_snapshot <- function(repo) {
  st <- as.data.frame(gert::git_status(repo = repo))
  files <- list.files(repo, recursive = TRUE)
  list(
    head = head_id(repo),
    status = st[order(st$file, st$staged), , drop = FALSE],
    content = vapply(
      files,
      \(f) paste(readLines(file.path(repo, f)), collapse = "\n"),
      character(1)
    )
  )
}

# A repository where a.R is staged with a new edit, b.R has an unstaged edit,
# and dir/c.R is a brand-new file nobody has staged.
local_staged_a_edited_b <- function(env = parent.frame()) {
  repo <- local_repo(env = env)
  write_file(repo, "a.R", "a <- 1")
  write_file(repo, "b.R", "b <- 1")
  quiet(git.commit("Add a and b", repo = repo))
  write_file(repo, "a.R", "a <- 2")
  quiet(git.add("a.R", repo = repo))
  write_file(repo, "b.R", "b <- 2")
  repo
}

n_parents <- function(repo, ref = "HEAD") {
  length(
    gert::git_commit_info(
      gert::git_commit_id(ref, repo = repo),
      repo = repo
    )$parents
  )
}

# Run code, throwing away anything it prints to the console (bullet lists and
# the like) but keeping its messages and its value.
quiet_out <- function(x) {
  utils::capture.output({
    res <- x
  })
  invisible(res)
}

n_commits <- function(repo) nrow(gert::git_log(max = 500, repo = repo))
