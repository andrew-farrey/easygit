# Start a project from your institution's template

Many institutions keep a set of project templates on their GitLab or
GitHub: a folder with the conventions, starter scripts, tests and
documents that every new project begins from. easygit can list them and
start a new project from one in a single command, so you never copy
folders by hand, delete a `.git` folder, or rename files one at a time.

This guide has two parts. The first is for people who start projects.
The second is for the people who keep the templates.

## Starting a project

### Tell easygit where the templates live

You do this once. Put it in your `.Rprofile`
([`usethis::edit_r_profile()`](https://usethis.r-lib.org/reference/edit.html)
opens it) so every R session knows:

``` r

options(
  easygit.template_source = "git.mycompany.com/standards/project-templates"
)
```

The first part is the server. The rest is the GitLab group (or GitHub
organization or user) that holds one project per template. Your team
will tell you the exact text to use.

### See what is on offer

``` r

git.template()
#> base              ready  template.yml  Plain starting point for R projects
#> data-request-r    ready  template.yml  Ad hoc data requests
#> recurring-report  stub   plain copy
```

A template marked `stub` is a placeholder that only holds a README.
easygit will not start a project from one. A template that says
`template.yml` carries its own instructions for adapting itself. A
`plain copy` template is copied as it is.

### Start the project

``` r

git.template_new("base", "ems-linkage-2026")
#> v Committed 3f2a9c1 on your computer: Start ems-linkage-2026 from template base (31 files)
#> v Started ems-linkage-2026 from template base in C:/work/ems-linkage-2026
#> i The first commit is on your computer only: nothing has been pushed. ...
```

That one command:

1.  downloads the template into a temporary folder,
2.  copies it into a new folder called `ems-linkage-2026` without the
    template’s history,
3.  applies the template’s own rules (see the second part),
4.  starts a new Git repository on the same branch name the template
    uses (`main` or `master`), and
5.  makes one first commit, whose message names the template and the
    exact template commit it came from.

Nothing is sent to a server. The name can use letters, digits, `.`, `_`
and `-`. The new folder goes in your current folder unless you give
`path =`. easygit refuses to write into a folder that already has files
in it.

If something goes wrong halfway, easygit removes only what it created,
so a failed attempt leaves no half-built folder behind. It also checks
the template (and every path in its `template.yml`) before it writes
anything. A template that holds symbolic links is refused, because on
Linux and macOS a link could pull in a file from outside the template.

If the new folder would sit inside a folder that is already a Git
repository, easygit says so, because the outer repository will see the
new folder too.

### Put it on the server too

``` r

git.template_new(
  "base", "ems-linkage-2026",
  create = TRUE, group = "epi-lab", push = TRUE
)
```

`create = TRUE` also creates the project on the server and connects your
new folder to it. `push = TRUE` sends the first commit. Because this
creates something on a server, easygit asks first and names the server
and group in the question. In a script, add `confirm = FALSE`. You can
also do it later with `git.project_new(push = TRUE)`.

### GitHub’s own template feature

GitHub can make a repository from a *template repository* by itself.
When your template lives on GitHub, is marked as a template repository,
and you use `create = TRUE` on the same server, easygit uses that route
(`method = "auto"`). GitHub creates the repository, easygit downloads
it, applies the template’s rules, and adds a second commit named
`Adapt template for ...`. That commit is pushed only if you ask with
`push = TRUE`.

easygit checks the template before GitHub creates anything. If a later
step fails, for example the push, the folder is kept and the message
says how to finish by hand. If the new repository cannot be downloaded
at all, the message names it and tells you to download it with
[`git.clone()`](https://andrew-farrey.github.io/easygit/reference/git.init.md)
or delete it with
[`git.project_delete()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md)
and try again.

In every other case easygit downloads the template and starts a fresh
repository, which works on any server, including a self-hosted one. Use
`method = "clone"` to always take that route, or `method = "native"` to
insist on GitHub’s, in which case easygit tells you what is missing if
it cannot.

## Keeping templates

### What goes in a template

A template is an ordinary project on your server, one per template, all
in the same group. Whatever is in it is what people get. A template that
holds nothing but a README (and `.gitkeep` files) counts as a stub.

You do not have to add anything else. A template without `template.yml`
is copied as it is.

### The template.yml file

Some templates need a few changes when a project starts from them: a
README that is named differently inside the template, a project file
named after the project, a place where the project name belongs. A
`template.yml` in the top folder of the template describes those
changes. easygit reads it as data. It never runs anything in a template.

Here is the file for a template that keeps its own README as `README.md`
and the project’s README as `README.project.md`:

``` yaml
description: Plain starting point for R projects.
skip:
  - README.md
  - "**/.gitkeep"
rename:
  README.project.md: README.md
  project.Rproj: "{{name}}.Rproj"
replace:
  config/project.R:
    - find: 'name = "example-project"'
      with: 'name = "{{name}}"'
```

- **`skip`** lists files to leave out. Patterns use `*` (anything inside
  one folder), `?` (one character) and `**/` (any number of folders, or
  none).
- **`rename`** maps a path in the template to its new path. `{{name}}`
  stands for the project name given to
  [`git.template_new()`](https://andrew-farrey.github.io/easygit/reference/git.template.md).
- **`replace`** changes literal text (not a pattern) inside a file. Use
  the file’s name as it is after renaming. `{{name}}` works here too.

The steps run in the order skip, rename, replace. `template.yml` itself
is removed from the new project. (With GitHub’s own route, GitHub’s
first commit still contains it, and the commit that adapts the project
deletes it.)

### Rules easygit enforces

- Every path must stay inside the project. A path that starts with `/`,
  `~` or a drive letter, or contains `..`, a backslash, or a `.git`
  folder, stops the whole operation before anything is written. A
  template can never write into the new project’s `.git`.
- A `skip` pattern also removes everything inside a folder it names, so
  `data/` and `docs/**` both skip the whole folder. A `skip` that names
  one file that is not there gives a warning.
- Paths are case sensitive. If a path in `template.yml` differs from a
  real one only in capitals, the warning names the real spelling.
- `replace` never edits a binary file. It warns and leaves the file
  alone.
- If every file in a template looks like a secret, easygit stops and
  says so rather than reporting a project it did not commit.
- `{{name}}` works in `replace` file names too, so you can write
  `R/{{name}}.R` after renaming a file to that name.
- `template.yml` is read as plain data. R code in it (a `!expr` tag) is
  never run.
- A `replace` whose text is not found gives a warning that names the
  file. It usually means the template changed and `template.yml` did
  not.
- A `rename` that would overwrite an existing file stops with an error.
- Keys easygit does not know are ignored, with a warning, so a newer
  `template.yml` still works with an older easygit.
- Files that look like secrets (`.Renviron`, keys, anything with “token”
  or “password” in the name) are never committed. Example files such as
  `.Renviron.example` are committed on purpose, because templates ship
  them.

### Marking a GitHub template

On GitHub, open the repository’s Settings, and under General tick
**Template repository**.
[`git.template()`](https://andrew-farrey.github.io/easygit/reference/git.template.md)
shows the flag in its `is_template` column. GitLab has no such flag, and
easygit does not need one: it downloads the template instead.
