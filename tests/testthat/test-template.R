test_that("source can carry the host or take it separately", {
  withr::local_options(easygit.template_source = NULL)
  a <- parse_template_source(
    "cphgit.uky.edu/kiprc-draft/standards/project-templates",
    NULL
  )
  expect_equal(a$host, "cphgit.uky.edu")
  expect_equal(a$path, "kiprc-draft/standards/project-templates")

  b <- parse_template_source("standards/project-templates", "git.example.com")
  expect_equal(b$host, "git.example.com")
  expect_equal(b$path, "standards/project-templates")

  withr::local_options(easygit.template_source = "git.example.com/lab/tpl")
  d <- parse_template_source(NULL, NULL)
  expect_equal(d$host, "git.example.com")
  expect_equal(d$path, "lab/tpl")
})

test_that("no source configured explains the option", {
  withr::local_options(easygit.template_source = NULL)
  expect_error(git.template(), "easygit.template_source")
})

test_that("git.template() lists GitLab templates and marks stubs", {
  local_signed_in()
  seen <- mock_api(list(
    "GET /groups/standards%2Fproject-templates/projects" = json(list(
      gl_template_project("base", 1, description = "Plain start"),
      gl_template_project("case-definition", 2),
      gl_template_project("dashboard-r", 3)
    )),
    "GET /projects/1/repository/tree" = tree_response(c(
      "README.md",
      "R",
      "template.yml"
    )),
    "GET /projects/2/repository/tree" = tree_response(c("README.md", "R")),
    "GET /projects/3/repository/tree" = tree_response(c(
      "README.md",
      ".gitkeep"
    ))
  ))
  out <- git.template(
    source = "standards/project-templates",
    host = "gitlab.example.com"
  )
  expect_equal(out$name, c("base", "case-definition", "dashboard-r"))
  expect_equal(out$status, c("ready", "ready", "stub"))
  expect_equal(out$manifest, c(TRUE, FALSE, FALSE))
  expect_true(all(is.na(out$is_template)))
  expect_equal(out$provider, rep("gitlab", 3))
  expect_equal(out$description[1], "Plain start")
  expect_equal(
    out$clone_url[1],
    "https://gitlab.example.com/standards/project-templates/base.git"
  )
  expect_match(seen$log[[1]]$url, "include_subgroups=false", fixed = TRUE)
})

test_that("git.template() lists GitHub templates", {
  local_signed_in()
  mock_api(list(
    "GET /orgs/acme/repos" = json(list(
      gh_template_repo("base", is_template = TRUE),
      gh_template_repo("scratch", is_template = FALSE)
    )),
    "GET /repos/acme/base/contents" = tree_response(c("README.md", "R")),
    "GET /repos/acme/scratch/contents" = tree_response("README.md")
  ))
  out <- git.template(source = "acme", host = "github.com")
  expect_equal(out$provider, c("github", "github"))
  expect_equal(out$is_template, c(TRUE, FALSE))
  expect_equal(out$status, c("ready", "stub"))
  expect_equal(out$project, c("acme/base", "acme/scratch"))
})

test_that("a GitHub user's templates are found when the name is not an organization", {
  local_signed_in()
  mock_api(list(
    "GET /orgs/ada/repos" = not_found(),
    "GET /users/ada/repos" = json(list(gh_template_repo(
      "base",
      owner = "ada"
    ))),
    "GET /repos/ada/base/contents" = tree_response("R")
  ))
  out <- git.template(source = "ada", host = "github.com")
  expect_equal(out$project, "ada/base")
})

test_that("an empty or missing tree counts as a stub", {
  local_signed_in()
  mock_api(list(
    "GET /groups/lab%2Ftpl/projects" = json(list(
      gl_template_project("new", 9, group = "lab/tpl")
    )),
    "GET /projects/9/repository/tree" = not_found()
  ))
  out <- git.template(source = "lab/tpl", host = "gitlab.example.com")
  expect_equal(out$status, "stub")
  expect_false(out$manifest)
})

test_that("print shows a line per template", {
  local_signed_in()
  mock_api(list(
    "GET /groups/lab%2Ftpl/projects" = json(list(
      gl_template_project("base", 1, group = "lab/tpl"),
      gl_template_project("dashboard-r", 3, group = "lab/tpl")
    )),
    "GET /projects/1/repository/tree" = tree_response(c("R", "template.yml")),
    "GET /projects/3/repository/tree" = tree_response("README.md")
  ))
  out <- git.template(source = "lab/tpl", host = "gitlab.example.com")
  shown <- paste(utils::capture.output(print(out)), collapse = "\n")
  expect_match(shown, "base")
  expect_match(shown, "dashboard-r")
  expect_match(shown, "stub")
})

test_that("a template is copied without history and adapted by its manifest", {
  local_identity()
  tpl <- local_template(base_files(), base_manifest())
  dest <- file.path(withr::local_tempdir(), "ems-link")
  out <- quiet(git.template_new(tpl, "ems-link", path = dest, confirm = FALSE))
  log <- gert::git_log(repo = dest)
  expect_equal(nrow(log), 1)
  expect_match(log$message, "^Start ems-link from template")
  expect_false(file.exists(file.path(dest, "template.yml")))
  expect_true(file.exists(file.path(dest, "ems-link.Rproj")))
  expect_false(file.exists(file.path(dest, "project.Rproj")))
  expect_equal(readLines(file.path(dest, "README.md")), "project readme")
  expect_match(
    readLines(file.path(dest, "config/project.R")),
    "name = \"ems-link\"",
    fixed = TRUE
  )
  expect_equal(out$template_commit, gert::git_commit_id(repo = tpl))
  expect_equal(out$method, "clone")
})

test_that("the first commit is reported as local only", {
  local_identity()
  tpl <- local_template(base_files())
  dest <- file.path(withr::local_tempdir(), "p2")
  msgs <- all_messages(
    git.template_new(tpl, "p2", path = dest, confirm = FALSE)
  )
  expect_match(msgs, "nothing has been pushed", ignore.case = TRUE)
  expect_match(msgs, "on your computer", ignore.case = TRUE)
})

test_that("the commit message names the template commit", {
  local_identity()
  tpl <- local_template(base_files())
  dest <- file.path(withr::local_tempdir(), "p1")
  quiet(git.template_new(tpl, "p1", path = dest, confirm = FALSE))
  expect_match(
    gert::git_log(repo = dest)$message,
    gert::git_commit_id(repo = tpl),
    fixed = TRUE
  )
})

test_that("a template with no manifest is copied as is", {
  local_identity()
  tpl <- local_template(base_files())
  dest <- file.path(withr::local_tempdir(), "plain")
  quiet(git.template_new(tpl, "plain", path = dest, confirm = FALSE))
  expect_equal(readLines(file.path(dest, "README.md")), "template readme")
  expect_true(file.exists(file.path(dest, "project.Rproj")))
})

test_that("dotfiles and binary files arrive intact and history does not", {
  local_identity()
  tpl <- local_template(list(
    .gitignore = "*.log",
    .Renviron.example = "SQL_ID=",
    logo.png = as.raw(0:255),
    `R/a.R` = "a <- 1"
  ))
  dest <- file.path(withr::local_tempdir(), "dots")
  quiet(git.template_new(tpl, "dots", path = dest, confirm = FALSE))
  expect_true(file.exists(file.path(dest, ".gitignore")))
  expect_true(file.exists(file.path(dest, ".Renviron.example")))
  expect_identical(
    readBin(file.path(dest, "logo.png"), "raw", 300),
    as.raw(0:255)
  )
  expect_equal(nrow(gert::git_log(repo = dest)), 1)
  expect_false(any(grepl("^Template$", gert::git_log(repo = dest)$message)))
  tracked <- gert::git_ls(repo = dest)$path
  expect_true(all(
    c(".gitignore", ".Renviron.example", "logo.png", "R/a.R") %in% tracked
  ))
})

test_that("a real secret in a template is left out of the commit with a warning", {
  local_identity()
  tpl <- local_template(list(
    .Renviron = "SQL_PW=hunter2",
    .Renviron.example = "SQL_PW=",
    `R/a.R` = "a <- 1"
  ))
  dest <- file.path(withr::local_tempdir(), "leaky")
  expect_warning(
    quiet(git.template_new(tpl, "leaky", path = dest, confirm = FALSE)),
    "secrets"
  )
  tracked <- gert::git_ls(repo = dest)$path
  expect_false(".Renviron" %in% tracked)
  expect_true(".Renviron.example" %in% tracked)
})

test_that("bad names are refused before anything is written", {
  local_identity()
  tpl <- local_template(base_files())
  parent <- withr::local_tempdir()
  bad <- c("", "a b", "../x", ".hidden", "-x", strrep("a", 101))
  for (name in bad) {
    dest <- file.path(parent, "out")
    expect_error(
      git.template_new(tpl, name, path = dest, confirm = FALSE),
      "name"
    )
    expect_false(dir.exists(dest))
  }
})

test_that("a non-empty destination is refused and left untouched", {
  local_identity()
  tpl <- local_template(base_files())
  dest <- withr::local_tempdir()
  writeLines("mine", file.path(dest, "keep.txt"))
  expect_error(
    git.template_new(tpl, "p", path = dest, confirm = FALSE),
    "not empty"
  )
  expect_equal(readLines(file.path(dest, "keep.txt")), "mine")
})

test_that("a stub template is refused with a clear message", {
  local_identity()
  tpl <- local_template(list(README.md = "soon", .gitkeep = ""))
  dest <- file.path(withr::local_tempdir(), "p")
  expect_error(
    git.template_new(tpl, "p", path = dest, confirm = FALSE),
    "placeholder"
  )
  expect_false(dir.exists(dest))
})

test_that("a failure leaves nothing behind", {
  local_identity()
  tpl <- local_template(
    base_files(),
    list(rename = list(README.md = "../escaped"))
  )
  dest <- file.path(withr::local_tempdir(), "p")
  expect_error(
    git.template_new(tpl, "p", path = dest, confirm = FALSE),
    "inside the project"
  )
  expect_false(dir.exists(dest))

  dir.create(dest)
  expect_error(
    git.template_new(tpl, "p", path = dest, confirm = FALSE),
    "inside the project"
  )
  expect_true(dir.exists(dest))
  expect_length(list.files(dest, all.files = TRUE, no.. = TRUE), 0)
})

test_that("resolve_template turns names, paths and addresses into clone addresses", {
  r <- resolve_template("base", "lab/tpl", "gitlab.example.com")
  expect_equal(r$url, "https://gitlab.example.com/lab/tpl/base.git")
  expect_equal(r$host, "gitlab.example.com")

  r <- resolve_template("lab/other/base", NULL, "gitlab.example.com")
  expect_equal(r$url, "https://gitlab.example.com/lab/other/base.git")

  r <- resolve_template("https://x.example.com/a/b.git", NULL, NULL)
  expect_equal(r$url, "https://x.example.com/a/b.git")
  expect_equal(r$host, "x.example.com")

  tpl <- local_template(base_files())
  r <- resolve_template(tpl, NULL, NULL)
  expect_equal(r$url, tpl)
  expect_true(is.na(r$host))
})

# Make the template "download" from a local repository, as if from a server.
local_fake_download <- function(tpl, env = parent.frame()) {
  real_clone <- gert_clone
  testthat::local_mocked_bindings(
    gert_clone = function(url, path, ...) {
      out <- real_clone(url = tpl, path = path, ...)
      gert::git_config_set("user.name", "Template Test", repo = path)
      gert::git_config_set("user.email", "template@example.com", repo = path)
      out
    },
    .env = env
  )
}

test_that("create = TRUE in a script aborts before any work", {
  local_identity()
  calls <- new.env()
  calls$clone <- 0
  testthat::local_mocked_bindings(
    gert_clone = function(...) {
      calls$clone <- calls$clone + 1
      stop("the template should not have been downloaded")
    }
  )
  dest <- file.path(withr::local_tempdir(), "p")
  expect_error(
    git.template_new(
      "lab/tpl/base",
      "p",
      path = dest,
      host = "gitlab.example.com",
      create = TRUE
    ),
    "confirm"
  )
  expect_equal(calls$clone, 0)
  expect_false(dir.exists(dest))
})

test_that("create = TRUE hands the new repository to git.project_new()", {
  local_identity()
  local_signed_in()
  local_fake_download(local_template(base_files()))
  seen <- new.env()
  testthat::local_mocked_bindings(
    git.project_new = function(...) {
      seen$args <- list(...)
      tibble::tibble(project = "lab/ems-link")
    }
  )
  dest <- file.path(withr::local_tempdir(), "ems-link")
  out <- quiet(git.template_new(
    "lab/tpl/base",
    "ems-link",
    path = dest,
    host = "gitlab.example.com",
    create = TRUE,
    group = "lab",
    visibility = "internal",
    push = TRUE,
    confirm = FALSE
  ))
  expect_equal(seen$args$name, "ems-link")
  expect_equal(seen$args$group, "lab")
  expect_equal(seen$args$visibility, "internal")
  expect_equal(seen$args$host, "gitlab.example.com")
  expect_true(seen$args$push)
  expect_true(seen$args$connect)
  expect_false(seen$args$confirm)
  expect_equal(seen$args$repo, dest)
  expect_equal(out$project[[1]]$project, "lab/ems-link")
})

test_that("push = TRUE needs create = TRUE", {
  tpl <- local_template(base_files())
  dest <- file.path(withr::local_tempdir(), "p")
  expect_error(
    git.template_new(tpl, "p", path = dest, push = TRUE, confirm = FALSE),
    "create"
  )
  expect_false(dir.exists(dest))
})

test_that("the question names the host and the destination", {
  local_identity()
  local_signed_in()
  local_fake_download(local_template(base_files()))
  testthat::local_mocked_bindings(
    git.project_new = function(...) tibble::tibble(project = "lab/ems-link")
  )
  local_answers("y")
  dest <- file.path(withr::local_tempdir(), "ems-link")
  msgs <- all_messages(git.template_new(
    "lab/tpl/base",
    "ems-link",
    path = dest,
    host = "gitlab.example.com",
    create = TRUE,
    group = "lab"
  ))
  expect_match(msgs, "gitlab.example.com", fixed = TRUE)
  expect_match(msgs, "ems-link", fixed = TRUE)
  expect_match(msgs, "lab", fixed = TRUE)
})

test_that("a refused server project keeps the local work and says so", {
  local_identity()
  local_signed_in()
  local_fake_download(local_template(base_files()))
  testthat::local_mocked_bindings(
    git.project_new = function(...) stop("GitLab answered HTTP 403.")
  )
  dest <- file.path(withr::local_tempdir(), "ems-link")
  msgs <- all_messages(expect_error(
    git.template_new(
      "lab/tpl/base",
      "ems-link",
      path = dest,
      host = "gitlab.example.com",
      create = TRUE,
      confirm = FALSE
    ),
    "403"
  ))
  expect_equal(nrow(gert::git_log(repo = dest)), 1)
  expect_match(msgs, "safe on your computer", ignore.case = TRUE)
})

test_that("choose_template_method covers every combination", {
  pick_method <- function(...) {
    args <- utils::modifyList(
      list(
        method = "auto",
        provider = "github",
        host = "github.com",
        template_host = "github.com",
        is_template = TRUE,
        create = TRUE,
        visibility = "private"
      ),
      list(...)
    )
    do.call(choose_template_method, args)
  }
  expect_equal(pick_method(), "native")
  expect_equal(pick_method(provider = "gitlab"), "clone")
  expect_equal(pick_method(is_template = FALSE), "clone")
  expect_equal(pick_method(create = FALSE), "clone")
  expect_equal(pick_method(host = "ghe.example.com"), "clone")
  expect_equal(pick_method(visibility = "internal"), "clone")
  expect_equal(pick_method(method = "clone"), "clone")
  expect_equal(pick_method(method = "native"), "native")

  expect_error(pick_method(method = "native", provider = "gitlab"), "GitHub")
  expect_error(
    pick_method(method = "native", is_template = FALSE),
    "template repository"
  )
  expect_error(pick_method(method = "native", create = FALSE), "create")
  expect_error(
    pick_method(method = "native", host = "ghe.example.com"),
    "same server"
  )
  expect_error(
    pick_method(method = "native", visibility = "internal"),
    "internal"
  )
})

test_that("auto picks GitHub's own generate and applies the manifest afterward", {
  local_identity()
  local_signed_in()
  tpl <- local_template(base_files(), base_manifest())
  local_fake_download(tpl)
  seen <- mock_api(list(
    "GET /repos/acme/base" = json(gh_template_repo("base", is_template = TRUE)),
    "POST /repos/acme/base/generate" = json(
      gh_template_repo("ems-link", is_template = FALSE),
      201
    )
  ))
  pushed <- new.env()
  pushed$n <- 0
  testthat::local_mocked_bindings(
    git.push = function(...) {
      pushed$n <- pushed$n + 1
    },
    git.project_new = function(...) stop("native route must not call this")
  )
  dest <- file.path(withr::local_tempdir(), "ems-link")
  out <- quiet(git.template_new(
    "acme/base",
    "ems-link",
    path = dest,
    host = "github.com",
    create = TRUE,
    group = "acme",
    confirm = FALSE
  ))
  post <- Filter(\(r) r$method == "POST", seen$log)[[1]]
  expect_match(post$url, "/repos/acme/base/generate", fixed = TRUE)
  expect_equal(post$body$owner, "acme")
  expect_equal(post$body$name, "ems-link")
  expect_true(post$body$private)
  expect_false(post$body$include_all_branches)

  expect_equal(out$method, "native")
  expect_equal(out$project[[1]]$project, "acme/ems-link")
  expect_equal(out$template_commit, gert::git_commit_id(repo = tpl))
  log <- gert::git_log(repo = dest)
  expect_equal(nrow(log), 2)
  expect_match(log$message[1], "^Adapt template for ems-link")
  expect_true(file.exists(file.path(dest, "ems-link.Rproj")))
  expect_false(file.exists(file.path(dest, "template.yml")))
  expect_equal(pushed$n, 0)
})

test_that("the native route pushes the adapted commit only when asked", {
  local_identity()
  local_signed_in()
  local_fake_download(local_template(base_files(), base_manifest()))
  mock_api(list(
    "GET /repos/acme/base" = json(gh_template_repo("base", is_template = TRUE)),
    "POST /repos/acme/base/generate" = json(
      gh_template_repo("ems-link", is_template = FALSE),
      201
    )
  ))
  pushed <- new.env()
  pushed$n <- 0
  testthat::local_mocked_bindings(
    git.push = function(...) {
      pushed$n <- pushed$n + 1
    }
  )
  dest <- file.path(withr::local_tempdir(), "ems-link")
  quiet(git.template_new(
    "acme/base",
    "ems-link",
    path = dest,
    host = "github.com",
    create = TRUE,
    group = "acme",
    push = TRUE,
    confirm = FALSE
  ))
  expect_equal(pushed$n, 1)
})

test_that("the native route makes no second commit without a manifest", {
  local_identity()
  local_signed_in()
  local_fake_download(local_template(base_files()))
  mock_api(list(
    "GET /repos/acme/base" = json(gh_template_repo("base", is_template = TRUE)),
    "POST /repos/acme/base/generate" = json(
      gh_template_repo("plain", is_template = FALSE),
      201
    )
  ))
  dest <- file.path(withr::local_tempdir(), "plain")
  quiet(git.template_new(
    "acme/base",
    "plain",
    path = dest,
    host = "github.com",
    create = TRUE,
    group = "acme",
    confirm = FALSE
  ))
  expect_equal(nrow(gert::git_log(repo = dest)), 1)
})

test_that("a GitLab template never uses the native route", {
  local_identity()
  local_signed_in()
  local_fake_download(local_template(base_files()))
  seen <- mock_api(list())
  testthat::local_mocked_bindings(
    git.project_new = function(...) tibble::tibble(project = "lab/p")
  )
  dest <- file.path(withr::local_tempdir(), "p")
  out <- quiet(git.template_new(
    "lab/tpl/base",
    "p",
    path = dest,
    host = "gitlab.example.com",
    create = TRUE,
    confirm = FALSE
  ))
  expect_equal(out$method, "clone")
  expect_length(seen$log, 0)
})

test_that("clone_when_ready retries and then succeeds", {
  withr::local_options(easygit.template_wait = 0)
  calls <- new.env()
  calls$n <- 0
  testthat::local_mocked_bindings(
    gert_clone = function(url, path, ...) {
      calls$n <- calls$n + 1
      if (calls$n < 3) {
        stop("repository not found")
      }
      dir.create(path)
      path
    }
  )
  dest <- file.path(withr::local_tempdir(), "x")
  expect_equal(clone_when_ready("https://github.com/a/b.git", dest), dest)
  expect_equal(calls$n, 3)
})

test_that("clone_when_ready gives up with a message that names the new project", {
  withr::local_options(easygit.template_wait = 0)
  testthat::local_mocked_bindings(
    gert_clone = function(...) stop("repository not found")
  )
  dest <- file.path(withr::local_tempdir(), "x")
  expect_error(
    clone_when_ready("https://github.com/a/b.git", dest, tries = 2L),
    "preparing"
  )
})

test_that("method = native without create fails before any work", {
  tpl <- local_template(base_files())
  dest <- file.path(withr::local_tempdir(), "p")
  expect_error(
    git.template_new(tpl, "p", path = dest, method = "native", confirm = FALSE),
    "create"
  )
  expect_false(dir.exists(dest))
})

# Review fix pass ---------------------------------------------------------------

test_that("a plain file at the destination is refused and left alone", {
  local_identity()
  tpl <- local_template(base_files())
  parent <- withr::local_tempdir()
  dest <- file.path(parent, "analysis.R")
  writeLines("my script", dest)
  expect_error(
    git.template_new(tpl, "analysis.R", path = dest, confirm = FALSE),
    "file"
  )
  expect_equal(readLines(dest), "my script")
})

test_that("git.template() leaves out shared and archived GitLab projects", {
  local_signed_in()
  seen <- mock_api(list(
    "GET /groups/lab%2Ftpl/projects" = json(list()),
    "GET /nothing" = json(list())
  ))
  git.template(source = "lab/tpl", host = "gitlab.example.com")
  expect_match(seen$log[[1]]$url, "with_shared=false", fixed = TRUE)
  expect_match(seen$log[[1]]$url, "archived=false", fixed = TRUE)
})

test_that("a manifest that reaches into .git stops everything before anything is written", {
  local_identity()
  tpl <- local_template(
    base_files(),
    list(rename = list(README.md = ".git/config"))
  )
  dest <- file.path(withr::local_tempdir(), "p")
  expect_error(
    git.template_new(tpl, "p", path = dest, confirm = FALSE),
    "inside the project"
  )
  expect_false(dir.exists(dest))
})

test_that("a template that holds symbolic links is refused", {
  local_identity()
  tpl <- local_template(base_files())
  testthat::local_mocked_bindings(
    find_symlinks = function(root, readlink = Sys.readlink) "notes.txt"
  )
  dest <- file.path(withr::local_tempdir(), "p")
  expect_error(
    git.template_new(tpl, "p", path = dest, confirm = FALSE),
    "symbolic link"
  )
  expect_false(dir.exists(dest))
})

test_that("a project made inside another repository is called out, with the right hint", {
  local_identity()
  outer <- local_repo()
  tpl <- local_template(base_files())
  dest <- file.path(outer, "inner")
  msgs <- all_messages(
    git.template_new(tpl, "inner", path = dest, confirm = FALSE)
  )
  expect_match(msgs, "inside another Git repository")
  expect_match(msgs, "repo = ", fixed = TRUE)
})

test_that("a template on a different server does not need a sign-in there", {
  local_identity()
  local_signed_in()
  local_fake_download(local_template(base_files()))
  testthat::local_mocked_bindings(
    server_context = function(host, ...) {
      stop("looked up ", host)
    },
    git.project_new = function(...) tibble::tibble(project = "lab/p")
  )
  dest <- file.path(withr::local_tempdir(), "p")
  out <- quiet(git.template_new(
    "https://github.com/acme/base.git",
    "p",
    path = dest,
    host = "gitlab.example.com",
    create = TRUE,
    confirm = FALSE
  ))
  expect_equal(out$method, "clone")
})

test_that("the native route checks the manifest before GitHub creates anything", {
  local_identity()
  local_signed_in()
  local_fake_download(local_template(
    base_files(),
    list(rename = list(README.md = "../escaped"))
  ))
  seen <- mock_api(list(
    "GET /repos/acme/base" = json(gh_template_repo("base", is_template = TRUE)),
    "POST /repos/acme/base/generate" = json(
      gh_template_repo("p", is_template = FALSE),
      201
    )
  ))
  dest <- file.path(withr::local_tempdir(), "p")
  expect_error(
    git.template_new(
      "acme/base",
      "p",
      path = dest,
      host = "github.com",
      create = TRUE,
      group = "acme",
      confirm = FALSE
    ),
    "inside the project"
  )
  posted <- vapply(seen$log, \(r) r$method == "POST", logical(1))
  expect_false(any(posted))
})

test_that("a failed push keeps the adapted folder instead of deleting it", {
  local_identity()
  local_signed_in()
  local_fake_download(local_template(base_files(), base_manifest()))
  mock_api(list(
    "GET /repos/acme/base" = json(gh_template_repo("base", is_template = TRUE)),
    "POST /repos/acme/base/generate" = json(
      gh_template_repo("ems-link", is_template = FALSE),
      201
    )
  ))
  testthat::local_mocked_bindings(
    git.push = function(...) stop("push rejected")
  )
  dest <- file.path(withr::local_tempdir(), "ems-link")
  expect_error(
    quiet(git.template_new(
      "acme/base",
      "ems-link",
      path = dest,
      host = "github.com",
      create = TRUE,
      group = "acme",
      push = TRUE,
      confirm = FALSE
    )),
    "push rejected"
  )
  expect_true(dir.exists(dest))
  expect_equal(nrow(gert::git_log(repo = dest)), 2)
})

test_that("when the generated repository cannot be downloaded the message says how to recover", {
  local_identity()
  local_signed_in()
  withr::local_options(easygit.template_wait = 0)
  tpl <- local_template(base_files(), base_manifest())
  real_clone <- gert_clone
  calls <- new.env()
  calls$n <- 0
  testthat::local_mocked_bindings(
    gert_clone = function(url, path, ...) {
      calls$n <- calls$n + 1
      if (calls$n > 1) {
        stop("repository not found")
      }
      real_clone(url = tpl, path = path, ...)
    }
  )
  mock_api(list(
    "GET /repos/acme/base" = json(gh_template_repo("base", is_template = TRUE)),
    "POST /repos/acme/base/generate" = json(
      gh_template_repo("ems-link", is_template = FALSE),
      201
    )
  ))
  dest <- file.path(withr::local_tempdir(), "ems-link")
  msgs <- all_messages(expect_error(
    git.template_new(
      "acme/base",
      "ems-link",
      path = dest,
      host = "github.com",
      create = TRUE,
      group = "acme",
      confirm = FALSE
    ),
    "preparing"
  ))
  expect_match(msgs, "git.project_delete", fixed = TRUE)
  expect_match(msgs, "acme/ems-link", fixed = TRUE)
  expect_false(dir.exists(dest))
})

test_that("a copy that fails aborts instead of committing a partial project", {
  local_identity()
  tpl <- local_template(base_files())
  testthat::local_mocked_bindings(
    file.copy = function(from, to, ...) rep(FALSE, length(from)),
    .package = "base"
  )
  dest <- file.path(withr::local_tempdir(), "p")
  expect_error(
    git.template_new(tpl, "p", path = dest, confirm = FALSE),
    "Could not copy"
  )
  expect_false(dir.exists(dest))
})

test_that("the new project keeps the branch name the template uses", {
  local_identity()
  for (branch in c("master", "main")) {
    tpl <- local_template(base_files(), branch = branch)
    dest <- file.path(withr::local_tempdir(), "p")
    quiet(git.template_new(tpl, "p", path = dest, confirm = FALSE))
    expect_equal(gert::git_branch(repo = dest), branch)
  }
})

# No deferred minors ------------------------------------------------------------

test_that("the branch is set even when the git program is missing", {
  local_identity()
  tpl <- local_template(base_files(), branch = "trunk")
  testthat::local_mocked_bindings(git_available = function() FALSE)
  dest <- file.path(withr::local_tempdir(), "p")
  quiet(git.template_new(tpl, "p", path = dest, confirm = FALSE))
  expect_equal(gert::git_branch(repo = dest), "trunk")
})

test_that("the native route does not call its adapting commit the first commit", {
  local_identity()
  local_signed_in()
  local_fake_download(local_template(base_files(), base_manifest()))
  mock_api(list(
    "GET /repos/acme/base" = json(gh_template_repo("base", is_template = TRUE)),
    "POST /repos/acme/base/generate" = json(
      gh_template_repo("ems-link", is_template = FALSE),
      201
    )
  ))
  dest <- file.path(withr::local_tempdir(), "ems-link")
  msgs <- all_messages(git.template_new(
    "acme/base",
    "ems-link",
    path = dest,
    host = "github.com",
    create = TRUE,
    group = "acme",
    confirm = FALSE
  ))
  expect_match(msgs, "nothing has been pushed", ignore.case = TRUE)
  expect_match(msgs, "adapts the template", fixed = TRUE)
  expect_no_match(msgs, "first commit")
})

test_that("group/name shorthand uses the server from the configured source", {
  withr::local_options(
    easygit.template_source = "git.corp.example/standards/project-templates"
  )
  tpl <- resolve_template("kiprc/base")
  expect_equal(tpl$url, "https://git.corp.example/kiprc/base.git")
  expect_equal(tpl$host, "git.corp.example")
})

test_that("a public project is flagged in the question, a private one is not", {
  local_identity()
  local_signed_in()
  local_fake_download(local_template(base_files()))
  testthat::local_mocked_bindings(
    git.project_new = function(...) tibble::tibble(project = "lab/p")
  )
  seen <- new.env()
  testthat::local_mocked_bindings(
    confirm_action = function(what, details = NULL, ...) {
      seen$details <- details
      invisible(TRUE)
    }
  )
  for (vis in c("public", "private")) {
    seen$details <- NULL
    dest <- file.path(withr::local_tempdir(), "p")
    quiet(git.template_new(
      "lab/tpl/base",
      "p",
      path = dest,
      host = "gitlab.example.com",
      create = TRUE,
      visibility = vis,
      group = "lab"
    ))
    flagged <- any(grepl("anyone", seen$details, ignore.case = TRUE))
    expect_equal(flagged, vis == "public")
  }
})

test_that("a failed start says what it removed, parent folders included", {
  local_identity()
  tpl <- local_template(base_files())
  testthat::local_mocked_bindings(
    file.copy = function(from, to, ...) rep(FALSE, length(from)),
    .package = "base"
  )
  top <- withr::local_tempdir()
  dest <- file.path(top, "a", "b", "p")
  msgs <- all_messages(expect_error(
    git.template_new(tpl, "p", path = dest, confirm = FALSE),
    "Could not copy"
  ))
  expect_match(msgs, "Removed", fixed = TRUE)
  expect_false(dir.exists(file.path(top, "a")))
  expect_true(dir.exists(top))
})

test_that("a template whose every file looks like a secret is not reported as started", {
  local_identity()
  tpl <- local_template(list(.Renviron = "KEY=1", `.env` = "A=1"))
  dest <- file.path(withr::local_tempdir(), "p")
  expect_error(
    suppressWarnings(
      git.template_new(tpl, "p", path = dest, confirm = FALSE)
    ),
    "secret"
  )
  expect_false(dir.exists(dest))
})

test_that("a signed-in user's own private templates are listed", {
  local_signed_in()
  seen <- mock_api(list(
    "GET /orgs/ada/repos" = not_found(),
    "GET /user/repos" = json(list(gh_template_repo("hidden", owner = "ada"))),
    "GET /user" = json(list(login = "Ada")),
    "GET /repos/ada/hidden/contents" = tree_response("R")
  ))
  out <- git.template(source = "ada", host = "github.com")
  expect_equal(out$project, "ada/hidden")
  urls <- vapply(seen$log, \(r) r$url, character(1))
  expect_true(any(grepl("affiliation=owner", urls, fixed = TRUE)))
  expect_false(any(grepl("/users/ada/repos", urls, fixed = TRUE)))
})

test_that("more than 100 templates, and more than 100 top-level files, are all seen", {
  local_signed_in()
  projects <- lapply(seq_len(130), \(i) {
    gl_template_project(sprintf("t%03d", i), id = i)
  })
  page <- \(req, items) {
    if (grepl("page=2($|&)", req$url)) {
      json(items[101:130])
    } else {
      json(items[1:100])
    }
  }
  files <- c(sprintf("f%03d", 1:140), "template.yml")
  mock_api(list(
    "GET /groups/" = \(req) page(req, projects),
    "GET /projects/1/repository/tree" = \(req) {
      if (grepl("page=2($|&)", req$url)) {
        json(lapply(files[101:141], \(n) list(name = n, type = "blob")))
      } else {
        json(lapply(files[1:100], \(n) list(name = n, type = "blob")))
      }
    },
    "GET /projects/" = tree_response("R")
  ))
  out <- git.template(
    source = "standards/project-templates",
    host = "gitlab.example.com"
  )
  expect_equal(nrow(out), 130)
  expect_true(out$manifest[out$name == "t001"])
})

# Coverage of the edges --------------------------------------------------------

test_that("an empty template list says so", {
  empty <- structure(
    tibble::tibble(name = character()),
    class = c("easygit_templates", "tbl_df", "tbl", "data.frame")
  )
  expect_match(
    paste(utils::capture.output(print(empty)), collapse = "\n"),
    "No templates found"
  )
})

test_that("print shows a template's description", {
  local_signed_in()
  mock_api(list(
    "GET /groups/lab%2Ftpl/projects" = json(list(
      gl_template_project(
        "base",
        1,
        group = "lab/tpl",
        description = "Plain start"
      )
    )),
    "GET /projects/1/repository/tree" = tree_response("R")
  ))
  out <- git.template(source = "lab/tpl", host = "gitlab.example.com")
  expect_match(
    paste(utils::capture.output(print(out)), collapse = "\n"),
    "Plain start"
  )
})

test_that("a server error while listing is passed on, not read as 'no templates'", {
  local_signed_in()
  mock_api(list(
    "GET /groups/lab%2Ftpl/projects" = json(list(message = "boom"), 500)
  ))
  expect_error(
    git.template(source = "lab/tpl", host = "gitlab.example.com"),
    "500"
  )
})

test_that("a server error while reading a template's files is passed on", {
  local_signed_in()
  mock_api(list(
    "GET /groups/lab%2Ftpl/projects" = json(list(
      gl_template_project("base", 1, group = "lab/tpl")
    )),
    "GET /projects/1/repository/tree" = json(list(message = "boom"), 500)
  ))
  expect_error(
    git.template(source = "lab/tpl", host = "gitlab.example.com"),
    "500"
  )
})

test_that("git.template_new() asks for a template and a usable name", {
  expect_error(git.template_new(), "must say which template")
  expect_error(git.template_new(""), "must say which template")
  expect_error(git.template_new("base"), "not a usable project name")
})

test_that("a template that cannot be downloaded says so and leaves nothing", {
  testthat::local_mocked_bindings(
    gert_clone = function(...) stop("Could not resolve host: git.example.com")
  )
  dest <- file.path(withr::local_tempdir(), "p")
  expect_error(
    quiet(git.template_new(
      "https://git.example.com/lab/base.git",
      "p",
      path = dest,
      confirm = FALSE
    )),
    "download the template"
  )
  expect_false(dir.exists(dest))
})

test_that("an empty folder that was already there is emptied, not removed, on failure", {
  local_identity()
  tpl <- local_template(list(.Renviron = "KEY=1", `.env` = "A=1"))
  dest <- file.path(withr::local_tempdir(), "p")
  dir.create(dest)
  msgs <- all_messages(suppressWarnings(expect_error(
    git.template_new(tpl, "p", path = dest, confirm = FALSE),
    "secret"
  )))
  expect_match(msgs, "Emptied the unfinished folder", fixed = TRUE)
  expect_true(dir.exists(dest))
  expect_length(list.files(dest, all.files = TRUE, no.. = TRUE), 0)
})

test_that("a template branch with an unusual name falls back to main", {
  expect_equal(template_branch(withr::local_tempdir()), "main")
  local_identity()
  tpl <- local_template(base_files(), branch = "release/2026")
  dest <- file.path(withr::local_tempdir(), "p")
  quiet(git.template_new(tpl, "p", path = dest, confirm = FALSE))
  expect_equal(gert::git_branch(repo = dest), "main")
})

test_that("clone_when_ready clears a half-made folder before it tries again", {
  withr::local_options(easygit.template_wait = 0)
  calls <- new.env()
  calls$n <- 0
  testthat::local_mocked_bindings(
    gert_clone = function(url, path, ...) {
      calls$n <- calls$n + 1
      dir.create(path, showWarnings = FALSE)
      if (calls$n == 1) {
        writeLines("partial", file.path(path, "partial.txt"))
        stop("repository not found")
      }
      path
    }
  )
  dest <- file.path(withr::local_tempdir(), "x")
  clone_when_ready("https://github.com/a/b.git", dest)
  expect_equal(calls$n, 2)
  expect_false(file.exists(file.path(dest, "partial.txt")))
})

test_that("method = native uses GitHub's own generate and stops if it cannot ask", {
  local_identity()
  local_signed_in()
  tpl <- local_template(base_files(), base_manifest())
  local_fake_download(tpl)
  mock_api(list(
    "GET /repos/acme/base" = json(gh_template_repo("base", is_template = TRUE)),
    "POST /repos/acme/base/generate" = json(
      gh_template_repo("ems-link", is_template = FALSE),
      201
    )
  ))
  dest <- file.path(withr::local_tempdir(), "ems-link")
  out <- quiet(git.template_new(
    "acme/base",
    "ems-link",
    path = dest,
    host = "github.com",
    create = TRUE,
    group = "acme",
    method = "native",
    confirm = FALSE
  ))
  expect_equal(out$method, "native")

  mock_api(list("GET /repos/acme/base" = not_found()))
  expect_error(
    quiet(git.template_new(
      "acme/base",
      "other",
      path = file.path(withr::local_tempdir(), "other"),
      host = "github.com",
      create = TRUE,
      group = "acme",
      method = "native",
      confirm = FALSE
    )),
    "404"
  )
})
