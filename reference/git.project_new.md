# Create, find, fork and delete projects on GitHub or GitLab

A **project** (GitLab) or **repository** (GitHub) is the copy of your
work that lives on the server. These commands manage them without
opening a web page, with the same vocabulary on both. `git.repo_new()`
and friends are aliases for people who think in GitHub terms.

## Usage

``` r
git.project_new(
  name,
  description = "",
  visibility = c("private", "internal", "public"),
  group = NULL,
  host = NULL,
  readme = FALSE,
  connect = TRUE,
  push = FALSE,
  confirm = TRUE,
  repo = "."
)

git.project_list(search = NULL, group = NULL, n = 30, host = NULL)

git.project_fork(
  project = NULL,
  group = NULL,
  host = NULL,
  confirm = TRUE,
  repo = ".",
  remote = NULL
)

git.project_delete(
  project = NULL,
  host = NULL,
  confirm = TRUE,
  repo = ".",
  remote = NULL
)

git.repo_new(
  name,
  description = "",
  visibility = c("private", "internal", "public"),
  group = NULL,
  host = NULL,
  readme = FALSE,
  connect = TRUE,
  push = FALSE,
  confirm = TRUE,
  repo = "."
)

git.repo_list(search = NULL, group = NULL, n = 30, host = NULL)

git.repo_fork(
  project = NULL,
  group = NULL,
  host = NULL,
  confirm = TRUE,
  repo = ".",
  remote = NULL
)

git.repo_delete(
  project = NULL,
  host = NULL,
  confirm = TRUE,
  repo = ".",
  remote = NULL
)
```

## Arguments

- name:

  Name of the new project. When you run `git.project_new()` inside a
  local repository and leave this out, the folder's name is used.

- description:

  One line saying what it is for.

- visibility:

  `"private"` (the default), `"internal"` or `"public"`.

- group:

  GitLab group (or `"group/subgroup"`) or GitHub organization to create
  or fork into. `NULL` means your own account. See
  [`git.group_new()`](https://andrew-farrey.github.io/easygit/reference/git.group_new.md)
  to create a GitLab group or subgroup, and
  [`git.group_list()`](https://andrew-farrey.github.io/easygit/reference/git.group_new.md)
  to see where you can work.

- host:

  Server name, for example `"git.mycompany.com"`.

- readme:

  Create the project with a starter README. Leave `FALSE` if you are
  about to push an existing repository into it (the usual case).

- connect:

  Inside a local repository: add the new project as its `origin` remote
  (or as `"gitlab"` / `"github"` if `origin` is taken).

- push:

  Also push the current branch to the new project. Needs
  `connect = TRUE` and at least one commit.

- confirm:

  Set to `FALSE` to skip the confirmation question (scripts).

- repo:

  Path to the local repository.

- search:

  Only list projects whose name or description contains this.

- n:

  How many projects to list.

- project:

  The project to act on, as `"group/name"` (GitLab) or `"owner/name"`
  (GitHub), on `host`. `NULL` means the project the current repository's
  remote points at.

- remote:

  Remote name or project address, when `project` is `NULL`.

## Value

`git.project_new()` and `git.project_fork()` invisibly return a one-row
tibble describing the project: `provider`, `host`, `project`,
`default_branch`, `visibility`, `url`, `clone_url` and the provider's
full record in `raw`. `git.project_list()` returns a tibble with one row
per project. `git.project_delete()` invisibly returns `TRUE`.

## Details

- `git.project_new()` creates an empty project on the server and, when
  you run it inside a local repository, connects the two (and can push
  your work up). This is how you move a repository onto a GitLab server.

- `git.project_list()` lists the projects you can reach.

- `git.project_fork()` copies someone else's project into your own
  space.

- `git.project_delete()` permanently deletes a project from the server.
  It is the most dangerous command in easygit, so it asks twice and
  makes you type the project's name.

Which server? Give `host`, for example `"git.mycompany.com"`,
`"gitlab.com"` or `"github.com"`. If you are signed in to only one
server, that one is used; otherwise easygit asks. Every command that
changes something names the server in its question, so you cannot create
a project in the wrong place by accident.

## GitHub and GitLab differences

- **Where it goes.** `group` is a GitLab *group* (or a subgroup path
  such as `"lab/team"`) or a GitHub *organization*. Leave it out for
  your own account.

- **Visibility.** `"private"` (only people you invite), `"public"`
  (anyone). `"internal"` means "any signed-in user of this server":
  GitLab has it everywhere, GitHub only for organizations on GitHub
  Enterprise.

- **Tokens.** GitLab needs the `api` permission; GitHub needs `repo`
  (and `delete_repo` to delete).

- **Deleting.** GitHub deletes immediately. GitLab may keep a project
  for a grace period first, depending on the server's settings.

See
[`vignette("github-gitlab")`](https://andrew-farrey.github.io/easygit/articles/github-gitlab.md)
for the full comparison.

## See also

Other provider:
[`git.browse()`](https://andrew-farrey.github.io/easygit/reference/git.browse.md),
[`git.group_new()`](https://andrew-farrey.github.io/easygit/reference/git.group_new.md),
[`git.project()`](https://andrew-farrey.github.io/easygit/reference/git.project.md),
[`git.remote_use()`](https://andrew-farrey.github.io/easygit/reference/git.remote_use.md),
[`git.sitrep()`](https://andrew-farrey.github.io/easygit/reference/git.sitrep.md),
[`git.ssh_key_new()`](https://andrew-farrey.github.io/easygit/reference/git.ssh_key_new.md)

## Examples

``` r
if (FALSE) { # \dontrun{
# Move the repository you are in onto your company's GitLab:
git.auth("git.mycompany.com")
git.project_new("analysis-2026", group = "epi-lab", host = "git.mycompany.com",
                push = TRUE)

# The same thing on GitHub:
git.project_new("analysis-2026", host = "github.com", push = TRUE)

git.project_list(search = "analysis", host = "git.mycompany.com")
} # }
```
