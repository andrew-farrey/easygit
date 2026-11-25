# Share and receive work: push, pull and fetch

- `git.push()` uploads your local commits to the remote (GitHub, GitLab,
  ...).

- `git.pull()` downloads new commits from the remote and brings them in.

- `git.fetch()` only *looks*: it downloads information about new remote
  commits without changing any of your files.

## Usage

``` r
git.push(remote = NULL, force = FALSE, confirm = TRUE, repo = ".")

git.fetch(remote = NULL, repo = ".")

git.pull(merge = FALSE, remote = NULL, repo = ".")
```

## Arguments

- remote:

  Name of the remote (usually `"origin"`). `NULL` uses the branch's own
  remote.

- force:

  Push even if it overwrites commits on the remote. Dangerous.

- confirm:

  Set to `FALSE` to skip confirmation questions (scripts).

- repo:

  Path to the repository.

- merge:

  For `git.pull()`: allow a merge commit when your branch and the remote
  have both moved on.

## Value

`git.push()` and `git.pull()` invisibly return `TRUE` when something was
transferred and `FALSE` when there was nothing to do (or, for
`git.pull()`, when it stopped to ask you to choose). `git.fetch()`
invisibly returns the number of new commits waiting on the remote.

## Details

`git.pull()` is deliberately cautious. It only fast-forwards (adds the
remote's new commits on top of yours) unless you ask it to merge with
`merge = TRUE`. If both you and the remote have new commits it stops and
explains instead of guessing. It never resolves conflicts for you.

`git.push()` refuses to overwrite remote work. Forced pushes
(`force = TRUE`) rewrite shared history, so they require a double
confirmation.

## See also

Other collaboration:
[`git.remote()`](https://andrew-farrey.github.io/easygit/reference/git.remote.md)

## Examples

``` r
# A sandbox with a local "remote" so we can practice safely
repo <- git.sandbox(remote = TRUE)
writeLines("x <- 1", file.path(repo, "analysis.R"))
git.commit("Add analysis", repo = repo)
#> ✔ Committed 32d9082 on your computer: Add analysis (1 file)
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.
git.push(repo = repo)
#> ℹ Pushing 1 commit to origin/main:
#> • 32d9082 Add analysis
#> ✔ Pushed to origin/main. Your commits are now shared.
git.pull(repo = repo)
#> ✔ Already up to date.
```
