# Fix up your last commit, or fetch an old version of a file

- `git.amend()` folds new edits (and/or a new message) into your most
  recent commit instead of making another one. It is the tidy way to
  keep working on one logical change: commit a small first version, then
  amend it as you go ("the repeated amend").

- `git.restore()` brings back a file as it was in an earlier commit,
  which is how you look at, or recover, the past. Your history is not
  changed: the old version simply arrives in your working folder as an
  edit, ready to review and commit (or discard).

## Usage

``` r
git.amend(
  message = NULL,
  files = NULL,
  all = FALSE,
  allow_risky = FALSE,
  confirm = TRUE,
  repo = "."
)

git.restore(file, from = "HEAD", confirm = TRUE, repo = ".")
```

## Arguments

- message:

  A new commit message. `NULL` keeps the old one.

- files, all, allow_risky:

  As in
  [`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md):
  which edits to fold in. With neither given, all changed files are
  included, except secrets. The edits you fold in get the same secret
  scan as a new commit, and `allow_risky = TRUE` turns it off.

- confirm:

  Set to `FALSE` to skip the confirmation question (scripts).

- repo:

  Path to the repository.

- file:

  The file to restore, relative to the repository. A folder or a pattern
  such as `"R/*.R"` restores every tracked file it covers. Whenever that
  would overwrite uncommitted edits, easygit lists the files and asks
  first, because those edits cannot be brought back.

- from:

  Where to take it from: a commit id from
  [`git.history()`](https://andrew-farrey.github.io/easygit/reference/git.history.md),
  a branch or tag name, or `"HEAD~2"` (two commits ago). The default,
  `"HEAD"`, is your latest commit, which makes `git.restore("file")`
  undo uncommitted edits to that one file.

## Value

`git.amend()` invisibly returns the new commit's id; `git.restore()`
invisibly returns the file name.

## Details

Amending *rewrites* a commit, so `git.amend()` refuses once the commit
is on the remote: others may already have it. Use a normal commit, or
[`git.revert()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md),
for pushed work. Because an amended commit has a new id, an amend can
always be taken back with
[`git.undo()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md).

## See also

Other saving work:
[`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md),
[`git.discard()`](https://andrew-farrey.github.io/easygit/reference/git.discard.md),
[`git.release()`](https://andrew-farrey.github.io/easygit/reference/git.release.md),
[`git.stash()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md),
[`git.tag()`](https://andrew-farrey.github.io/easygit/reference/git.tag.md)

## Examples

``` r
repo <- git.sandbox()
writeLines("x <- 1", file.path(repo, "analysis.R"))
git.commit("Start analysis", repo = repo)
#> ✔ Committed a1b3465 on your computer: Start analysis (1 file)
#> ℹ This repository has no remote yet, so it only exists on this computer.
writeLines("x <- 2", file.path(repo, "analysis.R"))
git.amend(confirm = FALSE, repo = repo) # same commit, newer contents
#> ✔ Amended. The commit is now `dfe3d5b`: Start analysis
#> ℹ Saved on your computer only. Run `git.push()` to share it, or `git.undo()` to move your branch back to where it was before.

# What did analysis.R look like one commit ago?
git.restore("analysis.R", from = "HEAD~1", confirm = FALSE, repo = repo)
#> ✔ Restored analysis.R from `4eff462`. It shows as an edit now: review it with `git.diff()`, keep it with `git.commit()`.
```
