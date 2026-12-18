# Everyday Git tasks from "Happy Git with R" that easygit now covers directly.

test_that("tags can be made, listed, shared and deleted", {
  repo <- local_repo(remote = TRUE)
  expect_output(print(git.tag(repo = repo)), "No tags yet")

  expect_error(git.tag_new("bad name", repo = repo), "without spaces")
  expect_error(git.tag_new(repo = repo), "without spaces")
  expect_error(git.tag_new("v1", ref = "nope", repo = repo), "not a commit")
  quiet(git.tag_new("v0.1.0", "First draft", repo = repo))
  expect_error(git.tag_new("v0.1.0", repo = repo), "already exists")

  write_file(repo, "a.R")
  quiet(git.commit("Second", repo = repo))
  quiet(git.tag_new("v0.2.0", push = TRUE, repo = repo))
  tags <- git.tag(repo = repo)
  expect_equal(tags$name, c("v0.2.0", "v0.1.0"))
  expect_equal(tags$message[1], "Second")
  expect_output(print(tags), "v0.2.0")
  remote <- git.remote(repo = repo)$url[1]
  expect_true("v0.2.0" %in% gert::git_tag_list(repo = remote)$name)
  expect_false("v0.1.0" %in% gert::git_tag_list(repo = remote)$name)

  withr::local_options(easygit.interactive = FALSE)
  expect_error(quiet(git.tag_delete("v0.1.0", repo = repo)), "needs a human")
  quiet(git.tag_delete(
    "v0.2.0",
    delete_remote = TRUE,
    confirm = FALSE,
    repo = repo
  ))
  expect_false("v0.2.0" %in% gert::git_tag_list(repo = repo)$name)
  expect_false("v0.2.0" %in% gert::git_tag_list(repo = remote)$name)
  expect_error(
    git.tag_delete("nothing", confirm = FALSE, repo = repo),
    "no tag"
  )
})

test_that("git.ignore() adds each pattern once", {
  repo <- local_repo()
  expect_error(git.ignore(repo = repo), "Say what to ignore")
  added <- quiet(git.ignore(c("data/raw/", "*.log"), repo = repo))
  expect_equal(added, c("data/raw/", "*.log"))
  added <- quiet(git.ignore(c("*.log", "notes.txt"), preset = "r", repo = repo))
  expect_false("*.log" %in% added)
  expect_true(all(
    c(".Rhistory", ".Rproj.user/", ".Renviron", "notes.txt") %in% added
  ))
  lines <- readLines(file.path(repo, ".gitignore"))
  expect_equal(sum(lines == "*.log"), 1L)
  expect_match(
    all_messages(git.ignore("*.log", repo = repo)),
    "Already ignored"
  )

  # ignored files stop appearing
  write_file(repo, "run.log")
  expect_false("run.log" %in% git.status(repo = repo)$file)
})

test_that("git.ignore(global = TRUE) writes to the personal file, never the project's", {
  repo <- local_repo()
  personal <- tempfile("global-ignore-")
  testthat::local_mocked_bindings(global_ignore_file = function() personal)
  quiet(git.ignore(preset = "r", global = TRUE))
  expect_true(".DS_Store" %in% readLines(personal))
  expect_false(".httr-oauth" %in% readLines(personal))
  expect_false(file.exists(file.path(repo, ".gitignore")))
})

test_that("remotes can be renamed, repointed, switched between HTTPS and SSH, and removed", {
  repo <- local_repo()
  quiet(git.remote_add("https://github.com/me/proj.git", repo = repo))

  expect_error(git.remote_rename("nope", "x", repo = repo), "No remote")
  expect_error(
    git.remote_rename("origin", "origin", repo = repo),
    "no remote has yet"
  )
  quiet(git.remote_rename("origin", "upstream", repo = repo))
  expect_equal(git.remote(repo = repo)$name, "upstream")

  quiet(git.remote_protocol("upstream", "ssh", repo = repo))
  expect_equal(git.remote(repo = repo)$url, "git@github.com:me/proj.git")
  expect_match(
    all_messages(git.remote_protocol("upstream", "ssh", repo = repo)),
    "already uses SSH"
  )
  quiet(git.remote_protocol("upstream", "https", repo = repo))
  expect_equal(git.remote(repo = repo)$url, "https://github.com/me/proj.git")

  quiet(git.remote_set_url(
    "upstream",
    "https://gitlab.example.com/team/proj.git",
    repo = repo
  ))
  expect_equal(
    git.remote(repo = repo)$url,
    "https://gitlab.example.com/team/proj.git"
  )
  expect_error(
    git.remote_set_url("upstream", "nonsense", repo = repo),
    "repository address"
  )

  withr::local_options(easygit.interactive = FALSE)
  expect_error(
    quiet(git.remote_remove("upstream", repo = repo)),
    "needs a human"
  )
  quiet(git.remote_remove("upstream", confirm = FALSE, repo = repo))
  expect_equal(nrow(git.remote(repo = repo)), 0L)
})

test_that("git.upstream() shows and sets what each branch follows", {
  repo <- local_repo(remote = TRUE)
  up <- git.upstream(repo = repo)
  expect_named(up, c("branch", "upstream", "ahead", "behind"))
  expect_equal(up$upstream, "origin/main")
  expect_equal(c(up$ahead, up$behind), c(0L, 0L))

  write_file(repo, "a.R")
  quiet(git.commit("Local", repo = repo))
  expect_equal(git.upstream(repo = repo)$ahead, 1L)

  quiet(git.branch_new("topic", repo = repo))
  expect_true(is.na(git.upstream("topic", repo = repo)$upstream))
  quiet(git.upstream("topic", to = "origin/main", repo = repo))
  expect_equal(git.upstream("topic", repo = repo)$upstream, "origin/main")
  expect_error(git.upstream("topic", to = "main", repo = repo), "origin/main")
})

test_that("git.branch_rename() renames locally and explains the server side", {
  repo <- local_repo(remote = TRUE)
  expect_error(git.branch_rename("main", repo = repo), "already exists")
  expect_error(git.branch_rename("bad name", repo = repo), "name")
  msgs <- all_messages(git.branch_rename("trunk", repo = repo))
  expect_match(msgs, "remote still knows it")
  expect_equal(repo_info(repo)$branch, "trunk")
  expect_error(
    git.branch_rename("x", old = "ghost", repo = repo),
    "no local branch"
  )
})

test_that("git.default_branch() validates and reads", {
  expect_error(git.default_branch("bad name"), "name")
  expect_true(is.character(quiet(git.default_branch())))
})

test_that("git.amend() folds edits into the last unpushed commit", {
  repo <- local_repo()
  write_file(repo, "analysis.R", "x <- 1")
  quiet(git.commit("Start analysis", repo = repo))
  first <- head_id(repo)
  expect_match(all_messages(git.amend(repo = repo)), "Nothing to amend")

  write_file(repo, "analysis.R", "x <- 2")
  withr::local_options(easygit.interactive = FALSE)
  expect_error(quiet(git.amend(repo = repo)), "needs a human")
  quiet(git.amend(confirm = FALSE, repo = repo))
  expect_false(identical(head_id(repo), first))
  expect_equal(git.history(n = 1, repo = repo)$message, "Start analysis")
  expect_equal(nrow(gert::git_status(repo = repo)), 0L)
  expect_equal(n_commits(repo), 2L)

  quiet(git.amend("Start the analysis", confirm = FALSE, repo = repo))
  expect_equal(git.history(n = 1, repo = repo)$message, "Start the analysis")
  expect_equal(n_commits(repo), 2L)

  # and it can be taken back
  quiet(git.undo(confirm = FALSE, repo = repo))
  expect_equal(git.history(n = 1, repo = repo)$message, "Start analysis")
})

test_that("git.amend() will not rewrite a commit that is already shared", {
  repo <- local_repo(remote = TRUE)
  write_file(repo, "shared.R")
  quiet(git.commit_push("Shared work", repo = repo))
  write_file(repo, "shared.R", "changed")
  err <- expect_error(
    quiet(git.amend(confirm = FALSE, repo = repo)),
    "already on the remote"
  )
  expect_match(conditionMessage(err), "git.revert")
})

test_that("git.restore() brings back an earlier version of a file", {
  repo <- local_repo()
  write_file(repo, "notes.txt", "version one")
  quiet(git.commit("v1", repo = repo))
  write_file(repo, "notes.txt", "version two")
  quiet(git.commit("v2", repo = repo))

  expect_error(git.restore(repo = repo), "which file")
  expect_error(
    git.restore("notes.txt", from = "nope", repo = repo),
    "not a commit"
  )
  expect_error(
    git.restore("ghost.txt", from = "HEAD~1", confirm = FALSE, repo = repo),
    "did not exist"
  )

  quiet(git.restore("notes.txt", from = "HEAD~1", repo = repo))
  expect_equal(readLines(file.path(repo, "notes.txt")), "version one")
  expect_equal(git.status(repo = repo)$status, "modified")

  # now there are uncommitted edits to it, so replacing them asks first
  withr::local_options(easygit.interactive = FALSE)
  expect_error(quiet(git.restore("notes.txt", repo = repo)), "needs a human")
  local_answers("y")
  quiet(git.restore("notes.txt", repo = repo))
  expect_equal(readLines(file.path(repo, "notes.txt")), "version two")
})

test_that("git.restore() on a folder or pattern asks before losing edits", {
  repo <- local_repo()
  write_file(repo, "R/a.R", "a <- 1")
  write_file(repo, "R/b.R", "b <- 1")
  quiet(git.commit("v1", repo = repo))
  write_file(repo, "R/a.R", "a <- 2")
  write_file(repo, "R/b.R", "b <- 2")
  quiet(git.commit("v2", repo = repo))
  write_file(repo, "R/a.R", "a <- 3 # not committed")

  expect_equal(unsaved_edits_under(repo, "R"), "R/a.R")
  expect_equal(unsaved_edits_under(repo, "R/*.R"), "R/a.R")
  expect_equal(unsaved_edits_under(repo, "R/b.R"), character())

  withr::local_options(easygit.interactive = FALSE)
  expect_error(
    quiet(git.restore("R", from = "HEAD~1", repo = repo)),
    "needs a human"
  )
  expect_error(
    quiet(git.restore("R/*.R", from = "HEAD~1", repo = repo)),
    "needs a human"
  )
  expect_equal(readLines(file.path(repo, "R/a.R")), "a <- 3 # not committed")

  local_answers("n")
  expect_error(
    quiet(git.restore("R", from = "HEAD~1", repo = repo)),
    "Canceled"
  )
  expect_equal(readLines(file.path(repo, "R/a.R")), "a <- 3 # not committed")

  local_answers("y")
  quiet(git.restore("R", from = "HEAD~1", repo = repo))
  expect_equal(readLines(file.path(repo, "R/a.R")), "a <- 1")
  expect_equal(readLines(file.path(repo, "R/b.R")), "b <- 1")
})

test_that("git.diff(from, to) compares points in history", {
  repo <- local_repo()
  write_file(repo, "a.R", "one")
  quiet(git.commit("one", repo = repo))
  quiet(git.tag_new("first", repo = repo))
  write_file(repo, "a.R", c("one", "two"))
  write_file(repo, "b.R", "new")
  quiet(git.commit("two", repo = repo))

  d <- git.diff(from = "first", repo = repo)
  expect_setequal(d$file, c("a.R", "b.R"))
  d <- git.diff(from = "HEAD~1", to = "HEAD", file = "a.R", repo = repo)
  expect_equal(d$file, "a.R")
  expect_equal(d$additions, 1L)
  expect_output(print(d), "a.R")
  expect_error(git.diff(from = "ghost", repo = repo), "not a commit")
  write_file(repo, "a.R", c("one", "two", "three"))
  expect_equal(git.diff(from = "HEAD", repo = repo)$additions, 1L)
})

test_that("git.sitrep() reports identity, tracking and each remote, offline", {
  repo <- local_repo(remote = TRUE)
  s <- git.sitrep(check = FALSE, repo = repo)
  expect_named(
    s,
    c(
      "remote",
      "host",
      "provider",
      "protocol",
      "project",
      "role",
      "can_push",
      "fork_of"
    )
  )
  expect_equal(s$remote, "origin")
  expect_equal(s$role, "unknown")
  out <- paste(capture.output(print(s)), collapse = "\n")
  expect_match(out, "Easy Git")
  expect_match(out, "following origin/main")
  expect_match(out, "role unknown")

  bare <- local_repo()
  expect_output(print(git.sitrep(check = FALSE, repo = bare)), "None")
})

test_that("git.sitrep() works out ours, theirs and fork from the server", {
  repo <- local_provider_repo()
  mock_api(list(
    "GET /projects/team%2Fsub%2Fproject" = json(list(
      path_with_namespace = "team/sub/project",
      forked_from_project = list(path_with_namespace = "lab/project"),
      permissions = list(project_access = list(access_level = 40))
    ))
  ))
  s <- git.sitrep(repo = repo)
  expect_equal(s$role, "fork")
  expect_equal(s$fork_of, "lab/project")
  expect_true(s$can_push)
  expect_output(print(s), "fork of lab/project")
  expect_output(print(s), "git.fork_sync")

  expect_equal(
    project_role(
      list(permissions = list(project_access = list(access_level = 20))),
      "gitlab"
    )$role,
    "theirs"
  )
  expect_equal(
    project_role(
      list(permissions = list(group_access = list(access_level = 30))),
      "gitlab"
    )$role,
    "ours"
  )
  gh <- project_role(
    list(
      fork = TRUE,
      parent = list(full_name = "a/b"),
      permissions = list(push = TRUE)
    ),
    "github"
  )
  expect_equal(c(gh$role, gh$fork_of), c("fork", "a/b"))
  expect_equal(
    project_role(list(permissions = list(push = FALSE)), "github")$role,
    "theirs"
  )
  expect_equal(
    project_role(list(permissions = list(push = TRUE)), "github")$role,
    "ours"
  )

  git_project <- {
    mock_api(list(
      "GET /projects/team%2Fsub%2Fproject" = json(list(
        default_branch = "main",
        permissions = list(project_access = list(access_level = 10))
      ))
    ))
    git.project(repo = repo)
  }
  expect_equal(git_project$role, "theirs")
  expect_false(git_project$can_push)
})

test_that("git.fork_sync() catches a fork up by fast-forwarding, never merging", {
  upstream_repo <- local_repo(remote = TRUE)
  fork <- local_clone(upstream_repo)
  maintainer <- local_clone(upstream_repo)
  quiet(git.remote_rename("origin", "upstream", repo = fork))

  write_file(maintainer, "new.R")
  quiet(git.commit_push("Maintainer work", repo = maintainer))
  before <- head_id(fork)
  withr::local_options(easygit.interactive = FALSE)
  expect_error(quiet(git.fork_sync(repo = fork)), "needs a human")
  expect_true(quiet(git.fork_sync(confirm = FALSE, repo = fork)))
  expect_false(identical(head_id(fork), before))
  expect_true(file.exists(file.path(fork, "new.R")))
  expect_match(
    all_messages(git.fork_sync(repo = fork)),
    "already has everything"
  )

  # a commit of its own means it can no longer simply catch up
  write_file(fork, "mine.R")
  quiet(git.commit("My own work on main", repo = fork))
  write_file(maintainer, "more.R")
  quiet(git.commit_push("More maintainer work", repo = maintainer))
  err <- expect_error(
    quiet(git.fork_sync(confirm = FALSE, repo = fork)),
    "commits of its own"
  )
  expect_match(conditionMessage(err), "branch")
})

test_that("git.fork_sync() adds the original project as upstream when the server says it is a fork", {
  repo <- local_provider_repo()
  bare <- local_bare_remote()
  mock_api(list(
    "GET /projects/team%2Fsub%2Fproject" = json(list(
      forked_from_project = list(
        path_with_namespace = "lab/project",
        http_url_to_repo = bare
      )
    ))
  ))
  root <- repo_root(repo)
  quiet(add_upstream_remote(
    root,
    repo_info(root),
    gert::git_remote_list(repo = root),
    "upstream"
  ))
  expect_equal(git.remote(repo = repo)$name, c("origin", "upstream"))
  expect_equal(git.remote(repo = repo)$url[2], bare)

  mock_api(list(
    "GET /projects/team%2Fsub%2Fproject" = json(list(permissions = list()))
  ))
  expect_error(
    add_upstream_remote(
      root,
      repo_info(root),
      gert::git_remote_list(repo = root),
      "other"
    ),
    "not a fork"
  )
})

test_that("git.mr_checkout() downloads a request's code as a local branch", {
  repo <- local_repo(remote = TRUE)
  remote <- git.remote(repo = repo)$url[1]
  other <- local_clone(repo)
  quiet(git.branch_new("feature", repo = other))
  write_file(other, "feature.R", "feature <- TRUE")
  quiet(git.commit("Feature work", repo = other))
  git_cli(c("push", remote, "HEAD:refs/pull/5/head"), other)

  testthat::local_mocked_bindings(
    provider_context = function(repo, remote, call) {
      list(provider = "github", url = git.remote(repo = repo)$url[1])
    }
  )
  msgs <- all_messages({
    res <- git.pr_checkout(5, repo = repo)
  })
  expect_equal(res, "pr-5")
  expect_match(msgs, "pull request 5")
  expect_equal(repo_info(repo)$branch, "pr-5")
  expect_true(file.exists(file.path(repo, "feature.R")))

  testthat::local_mocked_bindings(
    provider_context = function(repo, remote, call) {
      list(provider = "gitlab", url = git.remote(repo = repo)$url[1])
    }
  )
  git_cli(c("push", remote, "HEAD:refs/merge-requests/9/head"), repo)
  quiet(git.switch("main", repo = repo))
  expect_equal(quiet(git.mr_checkout(9, repo = repo)), "mr-9")
  expect_error(git.mr_checkout(0, repo = repo), "request number")
  quiet(git.switch("main", repo = repo))
  expect_error(quiet(git.mr_checkout(77, repo = repo)), "Could not download")
})

test_that("git.pull(stash = TRUE) shelves, pulls and restores uncommitted edits", {
  repo <- local_repo(remote = TRUE)
  other <- local_clone(repo)
  write_file(repo, "mine.R", "mine <- 1")
  quiet(git.commit_push("Mine", repo = repo))
  quiet(git.pull(repo = other))
  write_file(other, "theirs.R")
  quiet(git.commit_push("Theirs", repo = other))

  write_file(repo, "mine.R", "mine <- 2 # unsaved edit")
  err <- expect_error(quiet(git.pull(repo = repo)), "uncommitted")
  expect_match(conditionMessage(err), "stash = TRUE")

  msgs <- all_messages({
    res <- git.pull(stash = TRUE, repo = repo)
  })
  expect_true(res)
  expect_match(msgs, "Put your uncommitted edits back")
  expect_true(file.exists(file.path(repo, "theirs.R")))
  expect_equal(readLines(file.path(repo, "mine.R")), "mine <- 2 # unsaved edit")
  expect_equal(nrow(gert::git_stash_list(repo = repo)), 0L)
})

test_that("a pull whose new commits clash with stashed edits keeps them safe", {
  repo <- local_repo(remote = TRUE)
  other <- local_clone(repo)
  write_file(other, "README.md", "their version")
  quiet(git.commit_push("Their README", repo = other))
  write_file(repo, "README.md", "my unsaved version")
  msgs <- all_messages(quiet_out(git.pull(stash = TRUE, repo = repo)))
  expect_match(msgs, "clash")
  expect_equal(nrow(gert::git_stash_list(repo = repo)), 1L)
})

test_that("git.clone() completes owner/name on a server, and leaves real paths alone", {
  expect_equal(
    expand_shorthand("lab/project", "gitlab.example.com"),
    "https://gitlab.example.com/lab/project.git"
  )
  expect_equal(
    expand_shorthand("lab/sub/project.git", "git.example.edu"),
    "https://git.example.edu/lab/sub/project.git"
  )
  expect_equal(
    expand_shorthand("https://github.com/a/b.git"),
    "https://github.com/a/b.git"
  )
  expect_equal(
    expand_shorthand("git@github.com:a/b.git"),
    "git@github.com:a/b.git"
  )
  expect_equal(expand_shorthand("C:/data/repo"), "C:/data/repo")
  expect_equal(expand_shorthand("./sub/repo"), "./sub/repo")
  here <- tempdir()
  expect_equal(expand_shorthand(here), here)
})

test_that("a cloud-synced folder is flagged, a normal one is not", {
  expect_match(
    all_messages(warn_synced_folder("C:/Users/me/OneDrive/projects/x")),
    "cloud-synced"
  )
  expect_match(all_messages(warn_synced_folder("~/Dropbox/x")), "cloud-synced")
  expect_equal(all_messages(warn_synced_folder("C:/dev/x")), "")
})

test_that("git.init() warns about nesting a repository inside another", {
  outer <- local_repo()
  inner <- file.path(outer, "inner")
  msgs <- all_messages(git.init(inner))
  expect_match(msgs, "inside another Git repository")
})

test_that("git.browse() knows the extra pages on both providers", {
  rec <- new.env()
  rec$seen <- character()
  testthat::local_mocked_bindings(browse_url = function(url) {
    rec$seen <- c(rec$seen, url)
  })
  repo <- local_provider_repo()
  quiet(git.browse("issues", repo = repo))
  quiet(git.browse("commits", repo = repo))
  quiet(git.browse("tags", repo = repo))
  expect_match(rec$seen[1], "gitlab.example.com/team/sub/project/-/issues$")
  expect_match(rec$seen[2], "/-/commits/main$")
  expect_match(rec$seen[3], "/-/tags$")

  repo2 <- local_provider_repo("https://github.com/me/proj.git")
  rec$seen <- character()
  quiet(git.browse("issues", repo = repo2))
  quiet(git.browse("tags", repo = repo2))
  expect_equal(
    rec$seen,
    c("https://github.com/me/proj/issues", "https://github.com/me/proj/tags")
  )
})

test_that("git.remote_protocol() explains a remote that is a folder, not a server", {
  repo <- local_repo(remote = TRUE)
  expect_error(
    git.remote_protocol("origin", "ssh", repo = repo),
    "not a server address"
  )
})

test_that("git.fork_sync() has nothing to sync before the first commit", {
  repo <- local_repo()
  testthat::local_mocked_bindings(
    repo_info = function(root) list(branch = NA_character_)
  )
  expect_error(git.fork_sync(repo = repo), "nothing to sync")
})

test_that("git.fork_sync() looks the original up when there is no upstream remote yet", {
  upstream_repo <- local_repo(remote = TRUE)
  fork <- local_clone(upstream_repo)
  url <- git.remote(repo = fork)$url[1]
  asked <- new.env()
  testthat::local_mocked_bindings(
    add_upstream_remote = function(root, info, remotes, upstream, ...) {
      asked$upstream <- upstream
      gert::git_remote_add(url = url, name = upstream, repo = root)
    }
  )
  expect_match(
    all_messages(git.fork_sync(repo = fork)),
    "already has everything"
  )
  expect_equal(asked$upstream, "upstream")
})

test_that("git.fork_sync() explains a failed check, and a branch the original lacks", {
  upstream_repo <- local_repo(remote = TRUE)
  fork <- local_clone(upstream_repo)
  quiet(git.remote_rename("origin", "upstream", repo = fork))
  quiet(git.branch_new("my-branch", repo = fork))
  expect_error(
    quiet(git.fork_sync(repo = fork)),
    "no branch called"
  )
  testthat::local_mocked_bindings(
    gert_fetch = function(...) stop("could not resolve host")
  )
  expect_error(
    quiet(git.fork_sync(repo = fork)),
    "check the original project for updates"
  )
})

test_that("git.fork_sync(push = TRUE) also updates the fork on the server", {
  upstream_repo <- local_repo(remote = TRUE)
  fork <- local_clone(upstream_repo)
  maintainer <- local_clone(upstream_repo)
  quiet(git.remote_add(git.remote(repo = fork)$url[1], "upstream", repo = fork))
  write_file(maintainer, "new.R")
  quiet(git.commit_push("Maintainer work", repo = maintainer))
  pushed <- new.env()
  testthat::local_mocked_bindings(
    git.push = function(...) {
      pushed$yes <- TRUE
    }
  )
  quiet(git.fork_sync(confirm = FALSE, push = TRUE, repo = fork))
  expect_true(pushed$yes)
})

test_that("the original project's address comes from the server, or from its name", {
  repo <- local_repo()
  quiet(git.remote_add("https://github.com/me/proj.git", repo = repo))
  withr::local_dir(repo)
  local_signed_in()
  root <- repo_root(repo)
  add_with <- function(record, name) {
    mock_api(list("GET /repos/me/proj" = json(record)))
    quiet(add_upstream_remote(
      root,
      repo_info(root),
      gert::git_remote_list(repo = root),
      name
    ))
  }
  add_with(
    list(
      fork = TRUE,
      parent = list(
        full_name = "orig/proj",
        clone_url = "https://github.com/orig/proj.git"
      )
    ),
    "up1"
  )
  add_with(list(fork = TRUE, parent = list(full_name = "orig/proj")), "up2")
  remotes <- git.remote(repo = repo)
  expect_equal(
    remotes$url[remotes$name == "up1"],
    "https://github.com/orig/proj.git"
  )
  expect_equal(
    remotes$url[remotes$name == "up2"],
    "https://github.com/orig/proj.git"
  )
})

test_that("git.mr_checkout() picks the remote that matches the project", {
  repo <- local_repo(remote = TRUE)
  url <- git.remote(repo = repo)$url[1]
  quiet(git.remote_add(url, "mirror", repo = repo))
  other <- local_clone(repo)
  quiet(git.branch_new("feature", repo = other))
  write_file(other, "feature.R", "feature <- TRUE")
  quiet(git.commit("Feature work", repo = other))
  git_cli(c("push", url, "HEAD:refs/pull/5/head"), other)
  testthat::local_mocked_bindings(
    provider_context = function(repo, remote, call) {
      list(provider = "github", url = url)
    }
  )
  expect_equal(quiet(git.pr_checkout(5, repo = repo)), "pr-5")
  quiet(git.switch("main", repo = repo))
  expect_equal(
    quiet(git.pr_checkout(5, remote = "mirror", repo = repo)),
    "pr-5"
  )
})

test_that("amend needs a commit, a sensible message, and no half-done operation", {
  empty <- withr::local_tempdir()
  gert::git_init(empty)
  expect_error(git.amend(repo = empty), "no commit to amend")

  repo <- local_repo()
  expect_error(
    git.amend(message = c("a", "b"), repo = repo),
    "short description"
  )
  expect_error(git.amend(message = "  ", repo = repo), "short description")

  testthat::local_mocked_bindings(operation_in_progress = function(root) {
    "merge"
  })
  expect_error(check_nothing_in_progress(repo), "merge is in progress")
})

test_that("Git's personal ignore file is found, or set up, once", {
  testthat::local_mocked_bindings(
    git_config_global_get = function(name) "~/my-ignore",
    .package = "gert"
  )
  expect_equal(global_ignore_file(), path.expand("~/my-ignore"))

  rec <- new.env()
  testthat::local_mocked_bindings(
    git_config_global_get = function(name) stop("not set"),
    git_config_global_set = function(name, value) {
      rec$name <- name
      rec$value <- value
    },
    .package = "gert"
  )
  msgs <- all_messages({
    path <- global_ignore_file()
  })
  expect_equal(path, path.expand("~/.gitignore_global"))
  expect_equal(rec$name, "core.excludesfile")
  expect_match(msgs, "personal ignore file")
})

test_that("git.init(), git.clone() and git.identity() check what they are given", {
  expect_error(
    git.init(withr::local_tempdir(), branch = "bad name!"),
    "plain branch name"
  )
  expect_error(git.clone(), "must be the address")
  expect_error(git.identity("Only Name"), "both")
})

test_that("git.identity() reports a missing identity, and uses the global file outside a repository", {
  testthat::local_mocked_bindings(
    git_find = function(...) stop("not a repository"),
    git_config_global = function() {
      tibble::tibble(name = character(), value = character())
    },
    .package = "gert"
  )
  msgs <- all_messages({
    res <- git.identity()
  })
  expect_true(is.na(res$name))
  expect_match(msgs, "does not have your name and email")
})

test_that("git.clone() names the folder after the project", {
  rec <- new.env()
  testthat::local_mocked_bindings(
    gert_clone = function(url, path, ...) {
      rec$path <- path
      dir.create(path)
    }
  )
  withr::local_dir(withr::local_tempdir())
  quiet(git.clone("https://git.example.com/lab/analysis.git"))
  expect_equal(rec$path, "analysis")
})

test_that("stashing needs a first commit, and a staged diff works before one", {
  empty <- withr::local_tempdir()
  gert::git_init(empty)
  expect_error(git.stash(repo = empty), "before the first commit")
  skip_if_not(git_available())
  write_file(empty, "a.R", "a <- 1")
  gert::git_add("a.R", repo = empty)
  staged <- quiet_out(quiet(git.diff(what = "staged", repo = empty)))
  expect_equal(staged$file, "a.R")
  expect_equal(staged$additions, 1L)
})

test_that("the situation report copes with no identity and no commits", {
  x <- structure(
    tibble::tibble(),
    class = c("easygit_sitrep", "tbl_df", "tbl", "data.frame"),
    identity = list(name = NA_character_, email = NULL),
    default_branch_setting = "trunk",
    branch = NA_character_
  )
  out <- paste(utils::capture.output(print(x)), collapse = "\n")
  expect_match(out, "(not set) <(not set)>", fixed = TRUE)
  expect_match(out, "New repositories start on: trunk", fixed = TRUE)
  expect_match(out, "No commits yet")
})

test_that("a release with no notes and no files says so", {
  x <- structure(
    tibble::tibble(name = character(), size = numeric()),
    class = c("easygit_release_files", "tbl_df", "tbl", "data.frame"),
    release = list(
      tag = "v1",
      title = "v1",
      draft = FALSE,
      prerelease = FALSE,
      author = "ada",
      created = as.POSIXct(NA),
      url = "https://example.com/v1",
      notes = ""
    )
  )
  out <- paste(utils::capture.output(print(x)), collapse = "\n")
  expect_match(out, "(no notes)", fixed = TRUE)
  expect_match(out, "No files attached")
})

test_that("release files list their sizes", {
  x <- structure(
    tibble::tibble(name = c("a.zip", "b.zip"), size = c(2500000, NA)),
    class = c("easygit_release_files", "tbl_df", "tbl", "data.frame"),
    release = list(
      tag = "v1",
      title = "First",
      draft = TRUE,
      prerelease = TRUE,
      author = "ada",
      created = as.POSIXct("2026-12-01", tz = "UTC"),
      url = "https://example.com/v1",
      notes = "Some notes"
    )
  )
  out <- paste(utils::capture.output(print(x)), collapse = "\n")
  expect_match(out, "a.zip")
  expect_match(out, "Mb|MB")
  expect_match(out, "draft")
  expect_match(format_size(2500000), "Mb|MB")
})

test_that("a group list shows descriptions", {
  x <- structure(
    tibble::tibble(
      group = "lab",
      visibility = "private",
      description = "The lab"
    ),
    class = c("easygit_groups", "tbl_df", "tbl", "data.frame")
  )
  expect_output(print(x), "The lab")
})

test_that("branch rename and upstream need a branch, and a failure names the fix", {
  empty <- withr::local_tempdir()
  gert::git_init(empty)
  expect_error(git.branch_rename("new", repo = empty), "no branch to rename")
  expect_error(git.upstream(to = "origin/main", repo = empty), "no branch yet")

  repo <- local_repo(remote = TRUE)
  testthat::local_mocked_bindings(
    git_branch_set_upstream = function(...) stop("no such remote branch"),
    .package = "gert"
  )
  expect_error(
    git.upstream(to = "origin/ghost", repo = repo),
    "git.fetch"
  )
})

test_that("a remote name that does not exist lists the ones that do, or says there are none", {
  expect_error(
    check_remote_name("x", tibble::tibble(name = character())),
    "no remotes yet"
  )
  expect_error(
    check_remote_name("x", tibble::tibble(name = "origin")),
    "origin"
  )
})

test_that("git.default_branch() sets the name for new repositories", {
  store <- local_global_config()
  res <- quiet(git.default_branch("trunk"))
  expect_equal(store$init.defaultbranch, "trunk")
  expect_equal(res, "trunk")
})

test_that("git.default_branch() reads back what it just saved", {
  local_global_config()
  expect_true(is.na(quiet(git.default_branch())))
  quiet(git.default_branch("trunk"))
  expect_equal(quiet(git.default_branch()), "trunk")
  quiet(git.default_branch("develop"))
  expect_equal(quiet(git.default_branch()), "develop")
})

test_that("git.default_branch() reads a value that was set outside easygit", {
  local_global_config(list(init.defaultBranch = "main"))
  expect_equal(quiet(git.default_branch()), "main")
})

test_that("git.sitrep() reports the same default branch", {
  local_global_config()
  repo <- local_repo()
  quiet(git.default_branch("trunk"))
  s <- git.sitrep(check = FALSE, repo = repo)
  expect_equal(attr(s, "default_branch_setting"), "trunk")
  expect_output(print(s), "New repositories start on: trunk", fixed = TRUE)
})

test_that("git.init() starts on the branch git.default_branch() saved", {
  local_global_config()
  quiet(git.default_branch("trunk"))
  dir <- withr::local_tempdir()
  quiet(git.init(dir))
  expect_equal(
    readLines(file.path(dir, ".git", "HEAD")),
    "ref: refs/heads/trunk"
  )
})

test_that("an explicit branch beats the saved default, and main is the fallback", {
  local_global_config(list(init.defaultBranch = "trunk"))
  dir <- withr::local_tempdir()
  quiet(git.init(dir, branch = "develop"))
  expect_equal(
    readLines(file.path(dir, ".git", "HEAD")),
    "ref: refs/heads/develop"
  )

  local_global_config()
  dir2 <- withr::local_tempdir()
  quiet(git.init(dir2))
  expect_equal(
    readLines(file.path(dir2, ".git", "HEAD")),
    "ref: refs/heads/main"
  )

  local_global_config(list(init.defaultBranch = "not a branch!"))
  dir3 <- withr::local_tempdir()
  quiet(git.init(dir3))
  expect_equal(
    readLines(file.path(dir3, ".git", "HEAD")),
    "ref: refs/heads/main"
  )
})

test_that("the practice project is always on main", {
  local_global_config(list(init.defaultBranch = "trunk"))
  repo <- local_repo()
  expect_equal(repo_info(repo)$branch, "main")
})

test_that("tests cannot write the real global Git configuration", {
  # Without local_global_config(), the suite-wide guard is what answers
  expect_error(
    gert::git_config_global_set("easygit.test", "x"),
    "real global Git configuration"
  )
  expect_equal(nrow(gert::git_config_global()), 0L)
})

test_that("git.identity() can set the name for every repository", {
  rec <- new.env()
  testthat::local_mocked_bindings(
    git_config_global_set = function(name, value) {
      rec[[name]] <- value
    },
    .package = "gert"
  )
  quiet(git.identity("Ada Lovelace", "ada@example.com"))
  expect_equal(rec$user.name, "Ada Lovelace")
  expect_equal(rec$user.email, "ada@example.com")
})
