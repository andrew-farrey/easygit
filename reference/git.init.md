# Start or download a repository

- `git.init()` turns a folder into a Git repository.

- `git.clone()` downloads a repository from GitHub, GitLab or another
  host.

## Usage

``` r
git.init(path = ".", branch = NULL)

git.clone(url, path = NULL, branch = NULL, host = NULL)
```

## Arguments

- path:

  For `git.init()`: the folder to start tracking (created if needed).
  For `git.clone()`: where to put the download; `NULL` uses the
  repository's name in the current folder.

- branch:

  For `git.init()`: name of the first branch. `NULL`, the default, uses
  the name you saved with
  [`git.default_branch()`](https://andrew-farrey.github.io/easygit/reference/git.remote_rename.md),
  or `"main"` if you have not saved one. For `git.clone()`: which branch
  to check out (`NULL` for the remote's default).

- url:

  Web address or SSH address of the repository to download, or just
  `"owner/name"` (GitHub) or `"group/name"` (GitLab), completed using
  `host`.

- host:

  Server for an `"owner/name"` shorthand, for example `"github.com"` or
  `"git.mycompany.com"`. If you are signed in to only one server, that
  one is used.

## Value

The path to the repository, invisibly.

## See also

Other setup:
[`git.identity()`](https://andrew-farrey.github.io/easygit/reference/git.identity.md),
[`git.ignore()`](https://andrew-farrey.github.io/easygit/reference/git.ignore.md),
[`git.sandbox()`](https://andrew-farrey.github.io/easygit/reference/git.sandbox.md),
[`git.template()`](https://andrew-farrey.github.io/easygit/reference/git.template.md)

## Examples

``` r
dir <- file.path(tempdir(), "my-project")
git.init(dir)
#> ✔ Started a new Git repository in /tmp/RtmpC9dkEW/my-project
#> ℹ Next: add some files, then run `git.commit("First commit")`.
#> ℹ To put it on GitHub or GitLab, run `git.project_new(push = TRUE)`, or connect
#>   an existing project with `git.remote_add("<url>")`.
git.status(repo = dir)
#> Repository: /tmp/RtmpC9dkEW/my-project
#> Branch: (no commits yet)
#> 
#> ✔ Nothing to commit. Your working folder is clean.
```
