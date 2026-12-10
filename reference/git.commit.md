# Save your work: stage, commit, and (optionally) push

A *commit* is a saved snapshot of your project that lives on **your
computer**. Nothing is shared with anyone until you push (see
[`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)).

## Usage

``` r
git.commit(message, files = NULL, all = FALSE, allow_risky = FALSE, repo = ".")

git.commit_push(
  message,
  files = NULL,
  all = FALSE,
  allow_risky = FALSE,
  remote = NULL,
  if_behind = c("ask", "merge", "rebase", "stop"),
  repo = "."
)

git.stage(files = NULL, allow_risky = FALSE, repo = ".")

git.add(files = NULL, allow_risky = FALSE, repo = ".")

git.unstage(files = NULL, repo = ".")
```

## Arguments

- message:

  A short description of what you changed, in quotes, for example
  `"Updated analysis"`.

- files:

  Optional character vector of files or folders (relative to the
  repository root) to include. `NULL` means "everything that changed".

- all:

  If `TRUE`, stage everything that changed even if some files are
  already staged.

- allow_risky:

  If `TRUE`, allow files that look like secrets.

- repo:

  Path to the repository.

- remote:

  Remote to push to (`git.commit_push()` only). `NULL` uses the branch's
  own remote.

- if_behind:

  What `git.commit_push()` does when the remote has commits you do not
  have: `"ask"` (the default) shows both sides and asks how to combine
  them, then pushes; `"merge"` or `"rebase"` do so without asking;
  `"stop"` refuses. See
  [`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md).

## Value

`git.commit()` and `git.commit_push()` invisibly return an
`easygit_commit` object (id, message and files), or `NULL` when there
was nothing to commit. `git.stage()` or `git.add()`, and
`git.unstage()`, invisibly return the files they changed.

## Details

- `git.commit()` saves a snapshot. With no `files`, it commits
  everything that changed (new, edited and deleted files), unless you
  already staged specific files with `git.stage()` or `git.add()`, in
  which case only those are committed.

- `git.commit_push()` commits and then pushes in one step.

- `git.stage()` or `git.add()`, and `git.unstage()`, choose exactly
  which files go into the next commit, like checking and clearing the
  Staged boxes in the RStudio Git pane. Most people never need them. The
  two staging names are the same command; `git.add()` is the name Git
  itself uses.

**Secrets are protected.** Files such as `.Renviron`, `.env`,
`.Rhistory`, `.RData`, private keys and anything with "token", "secret"
or "password" in the name are never added automatically. They are
skipped with a warning. Add one on purpose with `allow_risky = TRUE`
(think twice!).

## See also

Other saving work:
[`git.amend()`](https://andrew-farrey.github.io/easygit/reference/git.amend.md),
[`git.discard()`](https://andrew-farrey.github.io/easygit/reference/git.discard.md),
[`git.release()`](https://andrew-farrey.github.io/easygit/reference/git.release.md),
[`git.stash()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md),
[`git.tag()`](https://andrew-farrey.github.io/easygit/reference/git.tag.md)

## Examples

``` r
repo <- git.sandbox()
writeLines("x <- 1", file.path(repo, "analysis.R"))
git.commit("Add analysis script", repo = repo)
#> ✔ Committed ad86fe3 on your computer: Add analysis script (1 file)
#> ℹ This repository has no remote yet, so it only exists on this computer.
git.history(repo = repo)
#> ad86fe3  just now      Easy Git          Add analysis script
#> 1a646d3  just now      Easy Git          Start the practice project
```
