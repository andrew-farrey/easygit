# List and start from institutional templates

Many institutions keep project templates on their GitLab or GitHub: a
folder of conventions, starter scripts and docs that every new project
begins from. `git.template()` lists the templates your institution
offers.

## Usage

``` r
git.template(source = NULL, host = NULL)

git.template_new(
  template,
  name,
  path = name,
  source = NULL,
  host = NULL,
  create = FALSE,
  group = NULL,
  visibility = c("private", "internal", "public"),
  push = FALSE,
  method = c("auto", "clone", "native"),
  confirm = TRUE
)
```

## Arguments

- source:

  Where the templates live: a GitLab group or subgroup path, or a GitHub
  organization or user. May start with the server name, as in the
  example above. `NULL` uses `getOption("easygit.template_source")`.

- host:

  Server name, for example `"git.mycompany.com"`. Overrides a server
  named in `source`.

- template:

  The template to start from: its name in `source`, a full
  `"group/name"` path on `host`, or a clone address.

- name:

  Name of the new project. Letters, digits, `.`, `_` and `-`. It
  replaces `{{name}}` in the template's `template.yml`.

- path:

  Folder for the new project. Defaults to `name` in the current folder.
  It must not exist or must be empty.

- create:

  Also create the project on the server and connect it (see
  [`git.project_new()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md)).
  Default `FALSE`: the new project stays on your computer.

- group:

  GitLab group or GitHub organization for the new project when
  `create = TRUE`. `NULL` means your own account.

- visibility:

  `"private"` (the default), `"internal"` or `"public"`, for
  `create = TRUE`.

- push:

  Also push the first commit. Needs `create = TRUE`.

- method:

  `"auto"` (the default) uses GitHub's own "generate from template" when
  the template is on GitHub, is marked as a template repository and
  `create = TRUE`, and otherwise downloads and re-initializes it.
  `"clone"` always downloads. `"native"` insists on GitHub's route and
  says what is missing when it cannot.

- confirm:

  Set to `FALSE` to skip the confirmation question (scripts).

## Value

`git.template()` returns a tibble with one row per template: `name`,
`description`, `status` (`"ready"` or `"stub"`), `manifest` (does it
carry a `template.yml`), `is_template` (GitHub's template flag, `NA` on
GitLab), `provider`, `host`, `project`, `url`, `clone_url` and the
provider's full record in `raw`. `git.template_new()` invisibly returns
a one-row tibble: `path`, `template`, `template_commit` (the template's
commit it was made from), `name`, `method`, and `project`, the server
project's row when `create = TRUE`.

## Details

Tell easygit where the templates live once, for example in your
`.Rprofile`:

    options(easygit.template_source = "git.mycompany.com/standards/project-templates")

The first part is the server and the rest is the GitLab group (or GitHub
organization or user) that holds one project per template. If you leave
the server out, give it in `host`.

A template that holds only a README is a placeholder, shown as `"stub"`.

`git.template_new()` starts a new project from one template. It
downloads the template, leaves its history behind, applies the
template's own adaptation rules (see below), starts a fresh repository
and makes one first commit on your computer. Nothing is pushed unless
you ask.

## The template.yml file

A template can carry a `template.yml` that tells easygit how to adapt
it. It is read as data and never run. Without one, the template is
copied as it is.

    skip:                 # files to leave out (globs: *, ?, **/)
      - README.md
      - "**/.gitkeep"
    rename:               # {{name}} is the new project's name
      README.project.md: README.md
      project.Rproj: "{{name}}.Rproj"
    replace:              # literal text, in the file's name after renaming
      config/project.R:
        - find: 'name = "example-project"'
          with: 'name = "{{name}}"'

Steps run in the order skip, rename, replace. A pattern such as `data/`
also skips everything inside that folder. Every path must stay inside
the project and may never touch `.git`; all of them are checked before
anything is written. A template that holds symbolic links is refused. A
`replace` whose text is not found gives a warning, which usually means
the template changed and its `template.yml` did not.

## See also

Other setup:
[`git.identity()`](https://andrew-farrey.github.io/easygit/reference/git.identity.md),
[`git.ignore()`](https://andrew-farrey.github.io/easygit/reference/git.ignore.md),
[`git.init()`](https://andrew-farrey.github.io/easygit/reference/git.init.md),
[`git.sandbox()`](https://andrew-farrey.github.io/easygit/reference/git.sandbox.md)

## Examples

``` r
if (FALSE) { # \dontrun{
options(easygit.template_source = "git.mycompany.com/standards/project-templates")
git.template()
git.template_new("base", "analysis-2026")

# Also create the project on the server and push the first commit:
git.template_new("base", "analysis-2026", create = TRUE, push = TRUE)
} # }
```
