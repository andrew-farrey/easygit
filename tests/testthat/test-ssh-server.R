local_ssh_home <- function(env = parent.frame()) {
  dir <- withr::local_tempdir(.local_envir = env)
  testthat::local_mocked_bindings(ssh_dir = function() dir, .env = env)
  dir
}

pub_line <- "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEXAMPLEKEYMATERIAL laptop"

test_that("git.ssh_key_new() creates a key and never replaces one", {
  skip_if_not(nzchar(Sys.which("ssh-keygen")) || nzchar(Sys.which("git")))
  dir <- local_ssh_home()
  res <- quiet(git.ssh_key_new(upload = FALSE, confirm = FALSE))
  expect_true(file.exists(file.path(dir, "id_ed25519")))
  expect_true(file.exists(res))
  expect_match(readLines(res, n = 1), "^ssh-ed25519 ")

  err <- expect_error(
    git.ssh_key_new(upload = FALSE, confirm = FALSE),
    "already have an SSH key"
  )
  expect_match(conditionMessage(err), "git.ssh_key_add")
  expect_true(file.exists(file.path(dir, "id_ed25519")))
})

test_that("a new key can be created and registered in one step", {
  skip_if_not(nzchar(Sys.which("ssh-keygen")) || nzchar(Sys.which("git")))
  local_ssh_home()
  local_signed_in()
  seen <- mock_api(list(
    "GET /user/keys" = json(list()),
    "POST /user/keys" = json(list(id = 1), 201)
  ))
  msgs <- all_messages(
    git.ssh_key_new("gitlab.example.com", title = "my laptop", confirm = FALSE)
  )
  expect_equal(seen$log[[2]]$method, "POST")
  expect_equal(seen$log[[2]]$body$title, "my laptop")
  expect_match(seen$log[[2]]$body$key, "^ssh-ed25519 ")
  expect_false(grepl("PRIVATE", seen$log[[2]]$body$key))
  expect_match(msgs, "Registered")
})

test_that("git.ssh_key_new() asks first", {
  skip_if_not(nzchar(Sys.which("ssh-keygen")) || nzchar(Sys.which("git")))
  dir <- local_ssh_home()
  withr::local_options(easygit.interactive = FALSE)
  expect_error(
    quiet(git.ssh_key_new(upload = FALSE)),
    "needs a human"
  )
  expect_length(list.files(dir), 0)
})

test_that("git.ssh_key_add() registers a key on each provider, once", {
  dir <- local_ssh_home()
  key <- file.path(dir, "id_ed25519.pub")
  writeLines(pub_line, key)
  local_signed_in()

  seen <- mock_api(list(
    "GET /user/keys" = json(list()),
    "POST /user/keys" = json(list(id = 1), 201)
  ))
  quiet(git.ssh_key_add("gitlab.example.com", confirm = FALSE))
  expect_equal(seen$log[[2]]$body$key, pub_line)
  expect_match(seen$log[[2]]$body$title, "easygit on")

  # already there (compared by key, ignoring the comment): nothing is sent
  seen <- mock_api(list(
    "GET /user/keys" = json(list(list(
      key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEXAMPLEKEYMATERIAL other-comment"
    )))
  ))
  msgs <- all_messages(git.ssh_key_add("github.com", confirm = FALSE))
  expect_match(msgs, "already has this key")
  expect_length(seen$log, 1)

  withr::local_options(easygit.interactive = FALSE)
  mock_api(list("GET /user/keys" = json(list())))
  expect_error(
    quiet(git.ssh_key_add("github.com")),
    "needs a human"
  )
})

test_that("git.ssh_key_add() checks what it is given", {
  dir <- local_ssh_home()
  expect_error(git.ssh_key_add("github.com"), "no SSH key to register")
  private <- file.path(dir, "id_ed25519")
  writeLines("-----BEGIN OPENSSH PRIVATE KEY-----", private)
  expect_error(
    git.ssh_key_add("github.com", key = private),
    "not a public key"
  )
  junk <- file.path(dir, "junk.pub")
  writeLines("hello", junk)
  expect_error(git.ssh_key_add("github.com", key = junk), "does not look like")
})

test_that("git.ssh_test() reports who the server thinks you are", {
  testthat::local_mocked_bindings(
    find_ssh_tool = function(name, call) "ssh"
  )
  testthat::local_mocked_bindings(
    run_tool = function(command, args, timeout) {
      list(
        status = 1L,
        stdout = "",
        stderr = "Hi ada! You've successfully authenticated, but GitHub does not provide shell access."
      )
    }
  )
  msgs <- all_messages({
    res <- git.ssh_test("github.com")
  })
  expect_true(res)
  expect_match(msgs, "ada")

  testthat::local_mocked_bindings(
    run_tool = function(command, args, timeout) {
      list(status = 0L, stdout = "Welcome to GitLab, @grace!\n", stderr = "")
    }
  )
  expect_match(all_messages(git.ssh_test("gitlab.example.com")), "grace")

  testthat::local_mocked_bindings(
    run_tool = function(command, args, timeout) {
      list(
        status = 255L,
        stdout = "",
        stderr = "git@github.com: Permission denied (publickey)."
      )
    }
  )
  msgs <- all_messages({
    res <- git.ssh_test("github.com")
  })
  expect_false(res)
  expect_match(msgs, "git.ssh_key_add")
})

test_that("git.auth(method = 'ssh') can create and register a key for you", {
  rec <- new.env()
  withr::local_options(easygit.interactive = TRUE)
  testthat::local_mocked_bindings(
    current_credential_helper = function() "manager",
    ssh_public_keys = function() character()
  )
  rec$made <- NULL
  testthat::local_mocked_bindings(
    git.ssh_key_new = function(host, ...) {
      rec$made <- host
      "key.pub"
    }
  )
  local_answers("y")
  quiet_out(git.auth("github.com", method = "ssh"))
  expect_equal(rec$made, "github.com")
})

test_that("key_material() ignores the comment", {
  expect_equal(
    key_material("ssh-ed25519 AAAA some comment here"),
    "ssh-ed25519 AAAA"
  )
  expect_equal(key_material("ssh-rsa AAAA"), "ssh-rsa AAAA")
})

# Branches on the server ---------------------------------------------------------

local_branch_server <- function(default = "main", env = parent.frame()) {
  repo <- local_repo(remote = TRUE, env = env)
  remote <- git.remote(repo = repo)$url[1]
  testthat::local_mocked_bindings(
    provider_context = function(repo, remote, call) {
      list(
        provider = "gitlab",
        host = "gitlab.example.com",
        api = "https://gitlab.example.com/api/v4",
        token = "glpat-fake-token",
        project_id = "team%2Fproject",
        path = "team/project"
      )
    },
    .env = env
  )
  list(repo = repo, remote = remote)
}

server_branches <- function(remote) {
  sub(
    "^refs/heads/",
    "",
    grep(
      "^refs/heads/",
      gert::git_remote_ls(remote = remote, repo = remote)$ref,
      value = TRUE
    )
  )
}

test_that("git.branch_delete_remote() removes a branch from the server only", {
  s <- local_branch_server()
  quiet(git.branch_new("old-idea", repo = s$repo))
  write_file(s$repo, "idea.R")
  quiet(git.commit_push("Idea", repo = s$repo))
  expect_true("old-idea" %in% server_branches(s$remote))
  mock_api(list(
    "GET /projects/team%2Fproject" = json(list(default_branch = "main"))
  ))

  withr::local_options(easygit.interactive = FALSE)
  expect_error(
    quiet(git.branch_delete_remote("old-idea", repo = s$repo)),
    "needs a human"
  )
  expect_error(
    quiet(git.branch_delete_remote("ghost", confirm = FALSE, repo = s$repo)),
    "no branch called"
  )
  expect_error(
    quiet(git.branch_delete_remote(confirm = FALSE, repo = s$repo)),
    "Say which branch"
  )

  expect_true(quiet(git.branch_delete_remote(
    "old-idea",
    confirm = FALSE,
    repo = s$repo
  )))
  expect_false("old-idea" %in% server_branches(s$remote))
  expect_true(
    "old-idea" %in% gert::git_branch_list(local = TRUE, repo = s$repo)$name
  )
})

test_that("deleting a teammate's unmerged server branch lists it and asks twice", {
  s <- local_branch_server()
  other <- local_clone(s$repo)
  quiet(git.branch_new("their-idea", repo = other))
  write_file(other, "their-idea.R")
  quiet(git.commit_push("Their unmerged idea", repo = other))
  mock_api(list(
    "GET /projects/team%2Fproject" = json(list(default_branch = "main"))
  ))

  work <- server_branch_unmerged(
    s$repo,
    "origin",
    gert::git_remote_ls(repo = s$repo, verbose = FALSE)$oid[
      gert::git_remote_ls(repo = s$repo, verbose = FALSE)$ref ==
        "refs/heads/their-idea"
    ],
    "main"
  )
  expect_equal(nrow(work$unmerged), 1L)
  expect_length(work$kept_in, 0L)

  # One "y" is not enough: the commit is nowhere else.
  local_answers("y", "no")
  expect_error(
    quiet(git.branch_delete_remote("their-idea", repo = s$repo)),
    "Canceled"
  )
  expect_true("their-idea" %in% server_branches(s$remote))

  local_answers("y", "I understand")
  msgs <- all_messages(git.branch_delete_remote("their-idea", repo = s$repo))
  expect_match(msgs, "LOSE 1 commit")
  expect_false("their-idea" %in% server_branches(s$remote))
})

test_that("a merged server branch is deleted after one question", {
  s <- local_branch_server()
  quiet(git.branch_new("done", repo = s$repo))
  write_file(s$repo, "done.R")
  quiet(git.commit_push("Finished", repo = s$repo))
  quiet(git.switch("main", repo = s$repo))
  quiet(git.merge("done", repo = s$repo))
  quiet(git.push(repo = s$repo))
  quiet(git.branch_delete("done", confirm = FALSE, repo = s$repo))
  mock_api(list(
    "GET /projects/team%2Fproject" = json(list(default_branch = "main"))
  ))

  local_answers("y")
  msgs <- all_messages(git.branch_delete_remote("done", repo = s$repo))
  expect_match(msgs, "already in main")
  expect_no_match(msgs, "Your own copy")
  expect_false("done" %in% server_branches(s$remote))
})

test_that("the project's default branch is protected from deletion", {
  s <- local_branch_server()
  mock_api(list(
    "GET /projects/team%2Fproject" = json(list(default_branch = "main"))
  ))
  err <- expect_error(
    quiet(git.branch_delete_remote("main", confirm = FALSE, repo = s$repo)),
    "default branch"
  )
  expect_match(conditionMessage(err), "git.project_default_branch")
  expect_true("main" %in% server_branches(s$remote))
})

test_that("git.project_default_branch() shows and changes it on both providers", {
  s <- local_branch_server()
  seen <- mock_api(list(
    "GET /projects/team%2Fproject" = json(list(default_branch = "main")),
    "PUT /projects/team%2Fproject" = json(list(default_branch = "trunk"))
  ))
  expect_equal(git.project_default_branch(repo = s$repo), "main")
  expect_match(
    all_messages(git.project_default_branch("main", repo = s$repo)),
    "already"
  )

  withr::local_options(easygit.interactive = FALSE)
  expect_error(
    quiet(git.project_default_branch("trunk", repo = s$repo)),
    "needs a human"
  )
  quiet(git.project_default_branch("trunk", confirm = FALSE, repo = s$repo))
  put <- seen$log[[length(seen$log)]]
  expect_equal(put$method, "PUT")
  expect_equal(put$body$default_branch, "trunk")

  testthat::local_mocked_bindings(
    provider_context = function(repo, remote, call) {
      list(
        provider = "github",
        host = "github.com",
        api = "https://api.github.com",
        token = "ghp_faketoken",
        project_id = "me/proj",
        path = "me/proj"
      )
    }
  )
  seen <- mock_api(list(
    "GET /repos/me/proj" = json(list(default_branch = "master")),
    "PATCH /repos/me/proj" = json(list(default_branch = "main"))
  ))
  quiet(git.project_default_branch("main", confirm = FALSE, repo = s$repo))
  expect_equal(seen$log[[2]]$method, "PATCH")
})

test_that("git.branch_rename(server = TRUE) renames everywhere, moving the default", {
  s <- local_branch_server()
  git_cli(c("symbolic-ref", "HEAD", "refs/heads/trunk"), s$remote)
  seen <- mock_api(list(
    "GET /projects/team%2Fproject" = json(list(default_branch = "main")),
    "PUT /projects/team%2Fproject" = json(list(default_branch = "trunk"))
  ))
  withr::local_options(easygit.interactive = FALSE)
  expect_error(
    quiet(git.branch_rename("trunk", server = TRUE, repo = s$repo)),
    "needs a human"
  )
  expect_equal(repo_info(s$repo)$branch, "main")

  msgs <- all_messages(git.branch_rename(
    "trunk",
    server = TRUE,
    confirm = FALSE,
    repo = s$repo
  ))
  expect_equal(repo_info(s$repo)$branch, "trunk")
  expect_equal(server_branches(s$remote), "trunk")
  expect_match(msgs, "default branch is now")
  expect_match(msgs, "Deleted")
  expect_true("PUT" %in% vapply(seen$log, function(r) r$method, character(1)))
  expect_equal(repo_info(s$repo)$upstream, "origin/trunk")
})

test_that("a rename on a server easygit cannot ask leaves the old name, and says so", {
  repo <- local_repo(remote = TRUE)
  remote <- git.remote(repo = repo)$url[1]
  msgs <- all_messages(git.branch_rename(
    "trunk",
    server = TRUE,
    confirm = FALSE,
    repo = repo
  ))
  expect_match(msgs, "could not ask this server")
  expect_setequal(server_branches(remote), c("main", "trunk"))
  expect_error(
    git.branch_rename("x", server = TRUE, confirm = FALSE, repo = local_repo()),
    "no remote"
  )
})

test_that("a passphrase key asks twice and refuses a mismatch before anything is made", {
  dir <- local_ssh_home()
  testthat::local_mocked_bindings(
    find_ssh_tool = function(name, call) "ssh-keygen"
  )
  rec <- new.env()
  rec$answers <- c("one", "two")
  testthat::local_mocked_bindings(
    read_secret = function(prompt) {
      out <- rec$answers[1]
      rec$answers <- rec$answers[-1]
      out
    }
  )
  expect_error(
    quiet(git.ssh_key_new(upload = FALSE, passphrase = TRUE, confirm = FALSE)),
    "did not match"
  )
  expect_length(list.files(dir), 0)
})

test_that("a passphrase is passed to ssh-keygen, and the key folder is made if missing", {
  home <- withr::local_tempdir()
  testthat::local_mocked_bindings(
    ssh_dir = function() file.path(home, "new", ".ssh"),
    find_ssh_tool = function(name, call) "ssh-keygen",
    read_secret = function(prompt) "open sesame"
  )
  rec <- new.env()
  testthat::local_mocked_bindings(
    run_tool = function(command, args, timeout) {
      rec$args <- args
      writeLines(
        "ssh-ed25519 AAAA test",
        paste0(args[which(args == "-f") + 1], ".pub")
      )
      list(status = 0L, stdout = "", stderr = "")
    }
  )
  pub <- quiet(git.ssh_key_new(
    upload = FALSE,
    passphrase = TRUE,
    confirm = FALSE
  ))
  expect_equal(rec$args[which(rec$args == "-N") + 1], "open sesame")
  expect_true(dir.exists(file.path(home, "new", ".ssh")))
  expect_true(file.exists(pub))
})

test_that("a failed ssh-keygen is reported with what it said", {
  local_ssh_home()
  testthat::local_mocked_bindings(
    find_ssh_tool = function(name, call) "ssh-keygen",
    run_tool = function(command, args, timeout) {
      list(status = 1L, stdout = "", stderr = "no space left on device")
    }
  )
  expect_error(
    quiet(git.ssh_key_new(upload = FALSE, confirm = FALSE)),
    "no space left on device"
  )
})

test_that("git.ssh_test() tells a network problem from a rejected key", {
  testthat::local_mocked_bindings(find_ssh_tool = function(name, call) "ssh")
  reply_with <- function(text) {
    testthat::local_mocked_bindings(
      run_tool = function(command, args, timeout) {
        list(status = 255L, stdout = "", stderr = text)
      },
      .env = parent.frame()
    )
  }
  reply_with("ssh: Could not resolve hostname git.example.com")
  expect_match(all_messages(git.ssh_test("git.example.com")), "VPN")
  reply_with("something odd happened")
  expect_match(
    all_messages(git.ssh_test("git.example.com")),
    "See the message above"
  )
})

test_that("ssh tools are found next to Git when they are not on the path", {
  root <- withr::local_tempdir()
  exe <- if (.Platform$OS.type == "windows") ".exe" else ""
  dir.create(file.path(root, "cmd"))
  dir.create(file.path(root, "usr", "bin"), recursive = TRUE)
  file.create(file.path(root, "cmd", paste0("git", exe)))
  tool <- file.path(root, "usr", "bin", paste0("ssh-keygen", exe))
  file.create(tool)
  testthat::local_mocked_bindings(
    Sys.which = function(names) {
      stats::setNames(
        if (names == "git") file.path(root, "cmd", paste0("git", exe)) else "",
        names
      )
    },
    .package = "base"
  )
  expect_equal(
    normalizePath(find_ssh_tool("ssh-keygen"), winslash = "/"),
    normalizePath(tool, winslash = "/")
  )
  expect_error(find_ssh_tool("ssh-nothing"), "which was not found")
})

test_that("a server branch cannot be deleted from a repository with no remote", {
  repo <- local_repo()
  expect_error(
    git.branch_delete_remote("old", confirm = FALSE, repo = repo),
    "no remote"
  )
})

test_that("a default branch name must be a single string", {
  s <- local_branch_server()
  mock_api(list(
    "GET /projects/team%2Fproject" = json(list(default_branch = "main"))
  ))
  expect_error(
    git.project_default_branch(c("a", "b"), repo = s$repo),
    "must be a branch name"
  )
})

test_that("a renamed branch that was never on the server has nothing to delete there", {
  s <- local_branch_server()
  quiet(git.branch_new("local-only", repo = s$repo))
  msgs <- all_messages({
    res <- rename_on_server(
      s$repo,
      "origin",
      "ghost",
      "local-only",
      NA_character_
    )
  })
  expect_false(res)
  expect_match(msgs, "nothing to delete there")
})

test_that("a server that refuses to delete a branch is reported, not fatal", {
  s <- local_branch_server()
  testthat::local_mocked_bindings(push_with_lease = function(...) {
    stop("protected branch")
  })
  msgs <- all_messages({
    res <- delete_server_branch(
      s$repo,
      "origin",
      "main",
      gert::git_info(repo = s$repo)$commit
    )
  })
  expect_false(res)
  expect_match(msgs, "protected branch")
  expect_match(msgs, "default branch")
})

test_that("a new commit after review prevents remote branch deletion", {
  repo <- local_repo(remote = TRUE)
  other <- local_clone(repo)
  quiet(git.branch_new("topic", repo = other))
  quiet(git.push(repo = other))
  write_file(other, "late.txt")
  quiet(git.commit("Late work", repo = other))
  late <- gert::git_info(repo = other)$commit
  send <- push_with_lease
  testthat::local_mocked_bindings(push_with_lease = function(...) {
    quiet(git.push(repo = other))
    send(...)
  })
  local_answers("y")
  expect_false(quiet(git.branch_delete_remote("topic", repo = repo)))
  expect_identical(server_branch_sha(repo, "origin", "topic"), late)
})
