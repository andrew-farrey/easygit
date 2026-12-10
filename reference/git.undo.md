# Take things back: undo, revert and reset

Git rarely loses anything, so almost every mistake can be taken back.
These commands are the safety net.

## Usage

``` r
git.undo(confirm = TRUE, repo = ".")

git.revert(commit = "HEAD", confirm = TRUE, repo = ".")

git.reset(to, mode = c("soft", "mixed", "hard"), confirm = TRUE, repo = ".")

git.reflog(n = 15, repo = ".")
```

## Arguments

- confirm:

  Set to `FALSE` to skip confirmation questions (scripts).

- repo:

  Path to the repository.

- commit:

  The commit to cancel out: a commit id from
  [`git.history()`](https://andrew-farrey.github.io/easygit/reference/git.history.md),
  or `"HEAD"` (the default) for the latest one.

- to:

  Where to move the branch: a commit id from
  [`git.history()`](https://andrew-farrey.github.io/easygit/reference/git.history.md),
  a branch name, or a position such as `"HEAD~1"` (one commit back) or
  `"HEAD~3"`.

- mode:

  What to do with the changes in the commits you move past: `"soft"`
  (the default) keeps them, staged and ready to commit again; `"mixed"`
  keeps the edits but unstages them; `"hard"` throws them away.

- n:

  How many entries to show.

## Value

`git.undo()`, `git.revert()` and `git.reset()` invisibly return `TRUE`
when they changed something and `FALSE` when they did nothing.
`git.reflog()` returns a tibble with columns `step`, `commit`, `when`,
`action` and `detail`.

## Details

- `git.undo()` takes back the last thing you did to your branch: a
  commit, a pull, a merge or a rebase. It is the one to try first. It
  shows you what it will do and asks before doing it.

- `git.revert()` makes a *new* commit that cancels out an earlier one.
  The earlier commit stays in the history, so this is the safe way to
  take back work that has already been pushed and shared.

- `git.reset()` moves your branch back to an earlier commit. It is the
  sharp tool: `mode = "hard"` also throws away the files' changes, so it
  asks twice.

- `git.reflog()` lists where your branch has been recently, newest
  first. It is the full record `git.undo()` works from, and it lets you
  find work that seems to have vanished.

## What can be undone, and what cannot

`git.undo()` only takes back steps that exist on *your computer*. If the
step is already on the remote (you pushed it), undoing it here would
leave your copy disagreeing with everyone else's, so easygit declines
and points you to `git.revert()` instead. It also stops if you have
uncommitted edits that undoing could overwrite: save them with
[`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
or shelve them with
[`git.stash()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md)
first.

Nothing is deleted. Git keeps the commits you moved past for about three
months, and `git.reflog()` lists them. After undoing a pull, merge or
rebase, running `git.undo()` again redoes it. After undoing a commit,
its changes are waiting in your working folder: commit them again with
[`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md).

Switching branches is not undone here. Go back with
[`git.switch()`](https://andrew-farrey.github.io/easygit/reference/git.branch.md).
Edits you never committed cannot be recovered by any of these; see
[`git.discard()`](https://andrew-farrey.github.io/easygit/reference/git.discard.md).

## Examples

``` r
repo <- git.sandbox()
writeLines("x <- 1", file.path(repo, "analysis.R"))
git.commit("Add analysis", repo = repo)
#> ✔ Committed f99a6fb on your computer: Add analysis (1 file)
#> ℹ This repository has no remote yet, so it only exists on this computer.

# Oops, that was the wrong file. Take the commit back (the file stays):
git.undo(confirm = FALSE, repo = repo)
#> ✔ Undone. main is back at `00deabd`.
#> ℹ The changes from that commit are staged in your working folder. Commit them again with `git.commit()`, or look with `git.status()`.
git.status(repo = repo)
#> Repository: /tmp/RtmpN4wZcn/easygit-sandbox-1d6b1d3dd6b6
#> Branch: main
#> ℹ Local only: this branch has not been pushed. Run `git.push()` to publish it.
#> 
#> Ready to commit (staged):
#>   new       analysis.R
#> 
#> Next: `git.commit("describe what you did")`

# See where the branch has been:
git.reflog(repo = repo)
#> Where your branch has been (newest first):
#> HEAD@{0}  00deabd just now    moved the branch (reset): moving to 00deabd
#> HEAD@{1}  f99a6fb just now    saved a commit: Add analysis
#> HEAD@{2}  00deabd just now    made the first commit: Start the practice project
#> Move back to any of these with git.reset("HEAD@{n}"). git.undo() steps back one.
```
