# Create, find and delete groups and subgroups

A **group** (GitLab) holds projects and other groups, so a team can
arrange its work as `lab/team/analysis` without everything sitting in
one flat list. A group inside another group is a **subgroup**. These
commands manage them without opening a web page.

## Usage

``` r
git.group_new(
  name,
  parent = NULL,
  description = "",
  visibility = c("private", "internal", "public"),
  path = NULL,
  host = NULL,
  confirm = TRUE
)

git.group_list(parent = NULL, search = NULL, n = 30, host = NULL)

git.group_delete(group, host = NULL, confirm = TRUE)
```

## Arguments

- name:

  Name of the new group, as people will read it. A web-safe `path` is
  made from it (`"Field Team"` becomes `field-team`) unless you give
  one.

- parent:

  Path of the group to create the subgroup in, such as `"lab"` or
  `"lab/team"`. Leave it out to create a top-level group.

- description:

  One line saying what the group is for.

- visibility:

  `"private"` (the default), `"internal"` (anyone with an account on
  this server) or `"public"`. A subgroup cannot be more visible than its
  parent.

- path:

  The group's address segment. Leave it out to derive it from `name`.

- host:

  Server name, for example `"git.mycompany.com"`.

- confirm:

  Set to `FALSE` to skip the confirmation question (scripts).

- search:

  Only list groups whose name or path contains this.

- n:

  How many to list.

- group:

  For `git.group_delete()`: the group's full path, such as `"lab/team"`.

## Value

`git.group_new()` invisibly returns a one-row tibble: `provider`,
`host`, `group` (the full path), `name`, `visibility`, `url`, `id` and
the server's full record in `raw`. `git.group_list()` returns a tibble
with one row per group. `git.group_delete()` invisibly returns `TRUE`.

## Details

- `git.group_new()` creates a group, or a subgroup when you name a
  `parent`.

- `git.group_list()` lists the groups you belong to, or the subgroups of
  one.

- `git.group_delete()` permanently deletes a group **and every project
  and subgroup inside it**. It asks twice and makes you type the group's
  path.

Put a project in a group or subgroup with
`git.project_new("name", group = "lab/team")`.

## GitHub

GitHub has no subgroups. Its **organizations** are one level deep, and
github.com does not let a program create or delete one: that is done on
the website (`https://github.com/organizations/plan`). So:

- `git.group_list()` works on GitHub and lists the organizations you
  belong to, which is what you give as `group` to
  [`git.project_new()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md).

- `git.group_new()` and `git.group_delete()` stop on GitHub and say what
  to do instead. The nearest GitHub idea to a subgroup is a nested
  *team* inside an organization. A team groups people and the access
  they have, not repositories, so easygit does not treat it as the same
  thing.

## Permissions

Creating a subgroup needs the Maintainer or Owner role on the parent
group. Creating a top-level group is often limited to administrators,
depending on the server's settings. Deleting needs the Owner role. The
token needs the `api` permission. When the server refuses, easygit says
which of these it probably was.

## See also

Other provider:
[`git.browse()`](https://andrew-farrey.github.io/easygit/reference/git.browse.md),
[`git.project()`](https://andrew-farrey.github.io/easygit/reference/git.project.md),
[`git.project_new()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md),
[`git.remote_use()`](https://andrew-farrey.github.io/easygit/reference/git.remote_use.md),
[`git.sitrep()`](https://andrew-farrey.github.io/easygit/reference/git.sitrep.md),
[`git.ssh_key_new()`](https://andrew-farrey.github.io/easygit/reference/git.ssh_key_new.md)

## Examples

``` r
if (FALSE) { # \dontrun{
git.group_list(host = "git.mycompany.com")

# A subgroup, then a project inside it
git.group_new("Field Team", parent = "lab", host = "git.mycompany.com")
git.project_new("survey-2026", group = "lab/field-team",
                host = "git.mycompany.com", push = TRUE)

git.group_list(parent = "lab", host = "git.mycompany.com")
git.group_delete("lab/field-team", host = "git.mycompany.com")
} # }
```
