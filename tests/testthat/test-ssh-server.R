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
