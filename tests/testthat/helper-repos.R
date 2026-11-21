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
  queue <- c(...)
  withr::local_options(easygit.interactive = TRUE, .local_envir = env)
  testthat::local_mocked_bindings(
    read_answer = function(prompt) {
      answer <- queue[1]
      queue <<- queue[-1]
      if (is.na(answer)) stop("easygit asked a question the test did not expect: ", prompt)
      answer
    },
    .env = env
  )
  invisible(NULL)
}

all_messages <- function(expr) {
  paste(testthat::capture_messages(expr), collapse = "")
}
