test_that("git.project_new() creates a GitLab project and connects the repository", {
  local_signed_in()
  repo <- local_repo()
  seen <- mock_api(list(
    "POST /projects" = json(gl_new_project(), 201)
  ))
  msgs <- all_messages({
    out <- git.project_new(
      "analysis",
      description = "Epi analysis",
      host = "gitlab.example.com",
      confirm = FALSE,
      repo = repo
    )
  })
  expect_equal(seen$log[[1]]$method, "POST")
  expect_equal(seen$log[[1]]$body$name, "analysis")
  expect_equal(seen$log[[1]]$body$visibility, "private")
  expect_equal(seen$log[[1]]$body$description, "Epi analysis")
  expect_false(seen$log[[1]]$body$initialize_with_readme)
  expect_equal(seen$log[[1]]$token, "glpat-fake-token")
  expect_equal(out$project, "team/analysis")
  expect_equal(out$clone_url, "https://gitlab.example.com/team/analysis.git")
  expect_match(msgs, "Created")
  expect_match(msgs, "Connected this repository")
  remotes <- quiet(git.remote(repo = repo))
  expect_equal(remotes$name, "origin")
  expect_equal(remotes$url, "https://gitlab.example.com/team/analysis.git")
})

test_that("git.project_new() uses the folder name when you leave the name out", {
  local_signed_in()
  repo <- local_repo()
  seen <- mock_api(list("POST /projects" = json(gl_new_project(), 201)))
  quiet(git.project_new(
    host = "gitlab.example.com",
    confirm = FALSE,
    repo = repo
  ))
  expect_equal(seen$log[[1]]$body$name, basename(repo))
})

test_that("a GitLab group is looked up and used", {
  local_signed_in()
  seen <- mock_api(list(
    "GET /namespaces/lab%2Fteam" = json(list(id = 77)),
    "POST /projects" = json(gl_new_project("lab/team/analysis"), 201)
  ))
  out <- quiet(git.project_new(
    "analysis",
    group = "lab/team",
    visibility = "internal",
    host = "gitlab.example.com",
    confirm = FALSE,
    repo = tempdir()
  ))
  expect_equal(seen$log[[2]]$body$namespace_id, 77)
  expect_equal(seen$log[[2]]$body$visibility, "internal")
  expect_equal(out$project, "lab/team/analysis")
})

test_that("git.project_new() works the same way on GitHub", {
  local_signed_in("ghp_faketoken")
  seen <- mock_api(list(
    "POST /user/repos" = json(gh_new_repo(), 201),
    "POST /orgs/lab/repos" = json(
      gh_new_repo("lab/analysis", private = FALSE),
      201
    )
  ))
  out <- quiet(git.project_new(
    "analysis",
    host = "github.com",
    readme = TRUE,
    confirm = FALSE,
    repo = tempdir()
  ))
  expect_match(seen$log[[1]]$url, "api.github.com/user/repos")
  expect_true(seen$log[[1]]$body$private)
  expect_true(seen$log[[1]]$body$auto_init)
  expect_equal(out$project, "me/analysis")
  expect_equal(out$visibility, "private")

  quiet(git.project_new(
    "analysis",
    group = "lab",
    visibility = "public",
    host = "github.com",
    confirm = FALSE,
    repo = tempdir()
  ))
  expect_match(seen$log[[2]]$url, "/orgs/lab/repos")
  expect_false(seen$log[[2]]$body$private)

  err <- expect_error(
    git.project_new(
      "x",
      visibility = "internal",
      host = "github.com",
      confirm = FALSE
    ),
    "Enterprise"
  )
})

test_that("git.project_new() asks first, names the server, and warns about public", {
  local_signed_in()
  repo <- local_repo()
  seen <- mock_api(list("POST /projects" = json(gl_new_project(), 201)))

  withr::local_options(easygit.interactive = FALSE)
  expect_error(
    quiet(git.project_new(
      "analysis",
      host = "gitlab.example.com",
      repo = repo
    )),
    "needs a human"
  )

  local_answers("n")
  msgs <- all_messages(
    expect_error(
      git.project_new(
        "analysis",
        visibility = "public",
        host = "gitlab.example.com",
        repo = repo
      ),
      "Canceled"
    )
  )
  expect_match(msgs, "gitlab.example.com")
  expect_match(msgs, "Anyone on the internet")
  expect_length(seen$log, 0)
  expect_equal(nrow(quiet(git.remote(repo = repo))), 0L)
})

test_that("git.project_new() checks its inputs and sign-in", {
  expect_error(
    git.project_new(host = "gitlab.example.com", repo = tempdir()),
    "needs a name"
  )
  expect_error(git.project_new("", host = "gitlab.example.com"), "needs a name")
  expect_error(
    git.project_new(
      "x",
      push = TRUE,
      connect = FALSE,
      host = "gitlab.example.com"
    ),
    "connect = TRUE"
  )
  testthat::local_mocked_bindings(auth_token = function(host) NULL)
  expect_error(
    git.project_new("x", host = "gitlab.example.com", confirm = FALSE),
    "not signed in"
  )
})

test_that("an existing origin is never replaced", {
  local_signed_in()
  repo <- local_repo()
  quiet(git.remote_add("https://github.com/me/old.git", repo = repo))
  mock_api(list("POST /projects" = json(gl_new_project(), 201)))
  msgs <- all_messages(quiet_out(git.project_new(
    "analysis",
    host = "gitlab.example.com",
    confirm = FALSE,
    repo = repo
  )))
  remotes <- quiet(git.remote(repo = repo))
  expect_equal(remotes$name, c("gitlab", "origin"))
  expect_equal(
    remotes$url[remotes$name == "origin"],
    "https://github.com/me/old.git"
  )
  expect_match(msgs, "remote_use")

  # both names taken: nothing is overwritten
  mock_api(list("POST /projects" = json(gl_new_project(), 201)))
  msgs <- all_messages(quiet_out(git.project_new(
    "again",
    host = "gitlab.example.com",
    confirm = FALSE,
    repo = repo
  )))
  expect_equal(nrow(quiet(git.remote(repo = repo))), 2L)
  expect_match(msgs, "was not connected")
})

test_that("push = TRUE uploads the work to the new project, even beside another remote", {
  local_signed_in()
  repo <- local_repo(remote = TRUE) # follows an existing origin and is up to date
  bare <- local_bare_remote()
  mock_api(list(
    "POST /projects" = json(gl_new_project(clone = bare), 201)
  ))
  msgs <- all_messages(quiet_out(git.project_new(
    "analysis",
    host = "gitlab.example.com",
    push = TRUE,
    confirm = FALSE,
    repo = repo
  )))
  expect_match(msgs, "Pushed")
  expect_equal(quiet(git.remote(repo = repo))$name, c("gitlab", "origin"))
  pushed <- gert::git_log(ref = "main", repo = bare)$message
  expect_equal(trimws(pushed), "Start the practice project")
  # the branch still follows origin
  expect_equal(repo_info(repo)$remote, "origin")
})

test_that("a failed push says the project exists and how to finish", {
  local_signed_in()
  repo <- local_repo()
  mock_api(list(
    "POST /projects" = json(
      gl_new_project(clone = file.path(tempdir(), "no-such-remote")),
      201
    )
  ))
  msgs <- all_messages(quiet_out(git.project_new(
    "analysis",
    host = "gitlab.example.com",
    push = TRUE,
    confirm = FALSE,
    repo = repo
  )))
  expect_match(msgs, "created, but the push did not work")
  expect_match(msgs, "git.auth")
})

test_that("git.project_list() lists GitLab projects and passes the search on", {
  local_signed_in()
  seen <- mock_api(list(
    "GET /projects" = json(list(
      list(
        path_with_namespace = "lab/analysis",
        visibility = "private",
        default_branch = "main",
        last_activity_at = "2026-11-20T10:00:00.000Z",
        description = "Epi",
        web_url = "https://gitlab.example.com/lab/analysis"
      ),
      list(
        path_with_namespace = "lab/old",
        visibility = "internal",
        default_branch = "master",
        last_activity_at = "2025-01-01T10:00:00.000Z",
        web_url = "https://gitlab.example.com/lab/old"
      )
    ))
  ))
  res <- git.project_list(search = "analysis", host = "gitlab.example.com")
  expect_equal(res$project, c("lab/analysis", "lab/old"))
  expect_equal(res$visibility, c("private", "internal"))
  expect_match(seen$log[[1]]$url, "membership=true")
  expect_match(seen$log[[1]]$url, "search=analysis")
  out <- paste(capture.output(print(res)), collapse = "\n")
  expect_match(out, "lab/analysis")
  expect_match(out, "internal")

  seen <- mock_api(list("GET /groups/lab%2Fteam/projects" = json(list())))
  res <- git.project_list(group = "lab/team", host = "gitlab.example.com")
  expect_equal(nrow(res), 0L)
  expect_match(seen$log[[1]]$url, "include_subgroups=true")
  expect_output(print(res), "No projects")
})

test_that("git.project_list() searches GitHub by filtering", {
  local_signed_in("ghp_faketoken")
  repo_rec <- function(name, private = TRUE) {
    list(
      full_name = name,
      private = private,
      default_branch = "main",
      pushed_at = "2026-11-20T10:00:00Z",
      html_url = paste0("https://github.com/", name)
    )
  }
  mock_api(list(
    "GET /user/repos" = json(list(
      repo_rec("me/analysis"),
      repo_rec("me/other", FALSE)
    ))
  ))
  res <- git.project_list(search = "ANALYSIS", host = "github.com")
  expect_equal(res$project, "me/analysis")
  expect_equal(res$visibility, "private")
  expect_equal(res$provider, "github")
})

test_that("git.project_fork() forks on both providers", {
  local_signed_in()
  seen <- mock_api(list(
    "POST /projects/lab%2Fanalysis/fork" = json(
      gl_new_project("me/analysis"),
      201
    ),
    "POST /repos/lab/analysis/forks" = json(gh_new_repo("me/analysis"), 202)
  ))
  withr::local_options(easygit.interactive = FALSE)
  expect_error(
    quiet(git.project_fork("lab/analysis", host = "gitlab.example.com")),
    "needs a human"
  )
  out <- quiet(git.project_fork(
    "lab/analysis",
    group = "me-group",
    host = "gitlab.example.com",
    confirm = FALSE
  ))
  expect_equal(seen$log[[1]]$body$namespace_path, "me-group")
  expect_equal(out$project, "me/analysis")

  out <- quiet(git.project_fork(
    "lab/analysis",
    host = "github.com",
    confirm = FALSE
  ))
  expect_match(seen$log[[2]]$url, "/repos/lab/analysis/forks")
  expect_null(seen$log[[2]]$body)
  expect_equal(out$project, "me/analysis")
})

test_that("git.project_delete() asks twice and makes you type the name", {
  local_signed_in()
  seen <- mock_api(list(
    "DELETE /projects/lab%2Fold" = json(list(message = "202 Accepted"), 202)
  ))

  withr::local_options(easygit.interactive = FALSE)
  expect_error(
    quiet(git.project_delete("lab/old", host = "gitlab.example.com")),
    "needs a human"
  )

  local_answers("y", "I understand", "wrong-name")
  expect_error(
    quiet(git.project_delete("lab/old", host = "gitlab.example.com")),
    "not the project's name"
  )
  local_answers("n")
  expect_error(
    quiet(git.project_delete("lab/old", host = "gitlab.example.com")),
    "Canceled"
  )
  expect_length(seen$log, 0)

  local_answers("y", "I understand", "lab/old")
  msgs <- all_messages({
    res <- git.project_delete("lab/old", host = "gitlab.example.com")
  })
  expect_true(res)
  expect_equal(seen$log[[1]]$method, "DELETE")
  expect_match(msgs, "Deleted")
  expect_match(msgs, "grace period")
})

test_that("git.project_delete() can be scripted and works on GitHub", {
  local_signed_in("ghp_faketoken")
  seen <- mock_api(list("DELETE /repos/me/old" = httr2::response(204)))
  quiet(git.project_delete("me/old", host = "github.com", confirm = FALSE))
  expect_match(seen$log[[1]]$url, "api.github.com/repos/me/old")
})

test_that("the project argument must look like group/name, and the current project is the default", {
  local_signed_in()
  expect_error(
    git.project_delete(
      "justaname",
      host = "gitlab.example.com",
      confirm = FALSE
    ),
    "group/name"
  )
  repo <- local_provider_repo()
  seen <- mock_api(list(
    "DELETE /projects/team%2Fsub%2Fproject" = json(list(), 202)
  ))
  quiet(git.project_delete(confirm = FALSE, repo = repo))
  expect_match(seen$log[[1]]$url, "team%2Fsub%2Fproject")
})

test_that("the repo_* aliases are the same commands", {
  expect_identical(git.repo_new, git.project_new)
  expect_identical(git.repo_list, git.project_list)
  expect_identical(git.repo_fork, git.project_fork)
  expect_identical(git.repo_delete, git.project_delete)
})

test_that("git.push() to a second remote publishes there without moving the upstream", {
  repo <- local_repo(remote = TRUE)
  bare <- local_bare_remote()
  quiet(git.remote_add(bare, name = "mirror", repo = repo))
  msgs <- all_messages(quiet_out(git.push(remote = "mirror", repo = repo)))
  expect_match(msgs, "first time")
  expect_equal(
    trimws(gert::git_log(ref = "main", repo = bare)$message),
    "Start the practice project"
  )
  expect_equal(repo_info(repo)$remote, "origin")
})

test_that("an internal GitHub Enterprise repository is created in an organization", {
  local_signed_in()
  seen <- mock_api(list(
    "POST /orgs/lab/repos" = json(
      list(
        full_name = "lab/analysis",
        name = "analysis",
        html_url = "https://github.corp.example.com/lab/analysis",
        clone_url = "https://github.corp.example.com/lab/analysis.git",
        private = TRUE,
        visibility = "internal"
      ),
      201
    )
  ))
  quiet(git.project_new(
    "analysis",
    group = "lab",
    visibility = "internal",
    host = "github.corp.example.com",
    confirm = FALSE,
    repo = tempdir()
  ))
  post <- Filter(\(r) r$method == "POST", seen$log)[[1]]
  expect_equal(post$body$visibility, "internal")
})

test_that("a GitHub organization's repositories are listed through its own endpoint", {
  local_signed_in()
  seen <- mock_api(list(
    "GET /orgs/lab/repos" = json(list(gh_template_repo("tool", owner = "lab")))
  ))
  out <- quiet(git.project_list(group = "lab", host = "github.com"))
  expect_equal(nrow(out), 1)
  expect_match(seen$log[[1]]$url, "/orgs/lab/repos", fixed = TRUE)
})

test_that("a server easygit cannot classify is explained, and one is picked when none is named", {
  local_signed_in()
  testthat::local_mocked_bindings(
    resolve_or_ask = function(host, ...) "other",
    pick_auth_host = function(only_signed_in = FALSE, call) "git.example.com"
  )
  expect_error(server_context(), "could not tell whether")
})

test_that("a project name or other text must be a single string", {
  expect_error(check_text(c("a", "b"), "title"), "single piece of text")
  expect_error(check_text(NA_character_, "title"), "single piece of text")
  expect_silent(check_text("fine", "title"))
})

test_that("a new project with no commits has nothing to push yet", {
  repo <- local_repo()
  path <- withr::local_tempdir()
  gert::git_init(path)
  msgs <- all_messages({
    res <- push_new_project(path, "origin", "git.example.com")
  })
  expect_false(res)
  expect_match(msgs, "no commits")
})
