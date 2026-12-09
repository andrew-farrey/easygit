# Helpers for testing the template commands without a network.

# A GitLab project record, as the group's project list returns it.
gl_template_project <- function(
  name,
  id,
  group = "standards/project-templates",
  host = "gitlab.example.com",
  description = NULL
) {
  list(
    id = id,
    name = name,
    path = name,
    path_with_namespace = paste0(group, "/", name),
    description = description,
    web_url = paste0("https://", host, "/", group, "/", name),
    http_url_to_repo = paste0("https://", host, "/", group, "/", name, ".git"),
    default_branch = "main",
    visibility = "internal",
    last_activity_at = "2026-12-01T10:00:00Z"
  )
}

# A GitHub repository record.
gh_template_repo <- function(
  name,
  owner = "acme",
  is_template = TRUE,
  description = NULL
) {
  list(
    name = name,
    full_name = paste0(owner, "/", name),
    description = description,
    is_template = is_template,
    html_url = paste0("https://github.com/", owner, "/", name),
    clone_url = paste0("https://github.com/", owner, "/", name, ".git"),
    default_branch = "main",
    private = TRUE,
    pushed_at = "2026-12-01T10:00:00Z"
  )
}

# The answer to "what is at the top of this repository?" (both providers).
tree_response <- function(names) {
  json(lapply(names, \(n) list(name = n, type = "blob")))
}

not_found <- function() json(list(message = "404 Not Found"), 404)

# A local repository that stands in for a template on a server. `files` is a
# named list: names are paths inside the template, values are text lines or raw
# bytes. `manifest` is an R list written out as template.yml. `branch` is the
# template's default branch.
local_template <- function(
  files,
  manifest = NULL,
  branch = "main",
  env = parent.frame()
) {
  root <- tempfile("easygit-template-")
  dir.create(root)
  root <- normalizePath(root, winslash = "/")
  withr::defer(unlink(root, recursive = TRUE, force = TRUE), envir = env)
  gert::git_init(root)
  git_cli(c("symbolic-ref", "HEAD", paste0("refs/heads/", branch)), root)
  gert::git_config_set("user.name", "Template Author", repo = root)
  gert::git_config_set("user.email", "author@example.com", repo = root)
  for (f in names(files)) {
    path <- file.path(root, f)
    dir.create(dirname(path), showWarnings = FALSE, recursive = TRUE)
    if (is.raw(files[[f]])) {
      writeBin(files[[f]], path)
    } else {
      writeLines(files[[f]], path)
    }
  }
  if (!is.null(manifest)) {
    yaml::write_yaml(manifest, file.path(root, "template.yml"))
  }
  gert::git_add(".", repo = root)
  gert::git_commit("Template", repo = root)
  root
}

# New repositories made by git.template_new() have no identity of their own, and
# libgit2 reads the real global config whatever HOME says. So the test version
# of git.init() also gives the new repository a throwaway identity.
local_identity <- function(env = parent.frame()) {
  real_init <- git.init
  testthat::local_mocked_bindings(
    git.init = function(path = ".", branch = "main") {
      out <- real_init(path, branch)
      gert::git_config_set("user.name", "Template Test", repo = path)
      gert::git_config_set("user.email", "template@example.com", repo = path)
      out
    },
    .env = env
  )
}

base_files <- function() {
  list(
    README.md = "template readme",
    README.project.md = "project readme",
    project.Rproj = "Version: 1.0",
    `config/project.R` = "project <- list(name = \"example-project\")"
  )
}

base_manifest <- function() {
  list(
    skip = list("README.md"),
    rename = list(
      README.project.md = "README.md",
      project.Rproj = "{{name}}.Rproj"
    ),
    replace = list(
      `config/project.R` = list(list(
        find = "name = \"example-project\"",
        with = "name = \"{{name}}\""
      ))
    )
  )
}
