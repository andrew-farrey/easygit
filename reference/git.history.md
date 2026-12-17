# Browse the commit history

`git.history()` lists recent commits, newest first, and marks the ones
that exist only on your computer so you always know what has and has not
been shared.

## Usage

``` r
git.history(n = 20, file = NULL, branch = "HEAD", repo = ".")
```

## Arguments

- n:

  How many commits to show. Defaults to 20.

- file:

  Optional file; show only commits that touched it.

- branch:

  Branch (or commit) to read history from. Defaults to the branch you
  are on.

- repo:

  Path to the repository.

## Value

A tibble with columns `commit` (short id), `author`, `time`, `message`
(first line), `merge`, `files` (how many files changed), `pushed`
(`TRUE`/`FALSE`, or `NA` when there is no remote branch to compare with)
and `id` (the full commit hash).

## See also

Other information:
[`git.diff()`](https://andrew-farrey.github.io/easygit/reference/git.diff.md),
[`git.glossary()`](https://andrew-farrey.github.io/easygit/reference/git.glossary.md),
[`git.help()`](https://andrew-farrey.github.io/easygit/reference/git.help.md),
[`git.status()`](https://andrew-farrey.github.io/easygit/reference/git.status.md)

## Examples

``` r
repo <- git.sandbox()
git.history(repo = repo)
#> a70f2c8  just now      Easy Git          Start the practice project

h <- git.history(n = 5, repo = repo)
h$message
#> [1] "Start the practice project"
```
