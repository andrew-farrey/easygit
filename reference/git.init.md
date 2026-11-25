# Start or download a repository

- `git.init()` turns a folder into a Git repository.

- `git.clone()` downloads a repository from GitHub, GitLab or another
  host.

## Usage

``` r
git.init(path = ".", branch = "main")

git.clone(url, path = NULL, branch = NULL)
```

## Arguments

- path:

  For `git.init()`: the folder to start tracking (created if needed).
  For `git.clone()`: where to put the download; `NULL` uses the
  repository's name in the current folder.

- branch:

  For `git.init()`: name of the first branch (default `"main"`). For
  `git.clone()`: which branch to check out (`NULL` for the remote's
  default).

- url:

  Web address or SSH address of the repository to download.

## Value

The path to the repository, invisibly.

## See also

Other setup:
[`git.identity()`](https://andrew-farrey.github.io/easygit/reference/git.identity.md),
[`git.sandbox()`](https://andrew-farrey.github.io/easygit/reference/git.sandbox.md)

## Examples

``` r
dir <- file.path(tempdir(), "my-project")
git.init(dir)
#> ✔ Started a new Git repository in /tmp/RtmpQXW2AR/my-project
#> ℹ Next: add some files, then run `git.commit("First commit")`.
#> ℹ To put it on GitHub or GitLab later, use `git.remote_add("<url>")` and
#>   `git.push()`.
git.status(repo = dir)
#> Repository: /tmp/RtmpQXW2AR/my-project
#> Branch: (no commits yet)
#> 
#> ✔ Nothing to commit. Your working folder is clean.
```
