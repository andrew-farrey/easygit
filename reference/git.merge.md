# Combine branches: merge and rebase

- `git.merge()` brings another branch's commits into the branch you are
  on.

- `git.update()` fetches the server's newest copy of a branch (the main
  branch unless you name another) and merges it into the branch you are
  on. It is the one-command way to catch your branch up.

- `git.merge_abort()` backs out of a merge that hit conflicts.

- `git.conflicts()` lists files that still have unresolved conflicts.

- `git.rebase()` replays your commits on top of another branch (by
  default the remote copy of your current branch). It produces a tidier
  history but *rewrites your commits*, so easygit asks first. If you
  have no commits of your own, it just moves your branch forward.

## Usage

``` r
git.merge(branch, squash = FALSE, ff = c("auto", "only", "never"), repo = ".")

git.update(branch = NULL, remote = NULL, repo = ".")

git.merge_abort(confirm = TRUE, repo = ".")

git.conflicts(repo = ".")

git.rebase(onto = NULL, confirm = TRUE, repo = ".")
```

## Arguments

- branch:

  Branch to merge into the current one. For `git.update()`, the branch
  to catch up with; `NULL` uses `main`, or `master` if that is what the
  server has.

- squash:

  Combine all of the branch's commits into one (staged, not yet
  committed).

- ff:

  How to treat a fast-forward: `"auto"` (the default) fast-forwards when
  possible and makes a merge commit when it must; `"only"` stops unless
  a fast-forward is possible; `"never"` always makes a merge commit.

- repo:

  Path to the repository.

- remote:

  Remote to fetch from in `git.update()`. `NULL` uses the usual one.

- confirm:

  Set to `FALSE` to skip confirmation questions (scripts).

- onto:

  Branch to rebase on. `NULL` uses the upstream of the current branch.

## Value

`git.merge()` invisibly returns `TRUE` for a clean merge and `FALSE` if
it stopped on conflicts. `git.conflicts()` returns a tibble of
conflicting files. `git.rebase()` invisibly returns the number of
commits replayed (`NA` if it stopped on conflicts).

## Details

A squash merge that stops on conflicts is finished with
[`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md),
not
[`git.continue()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md).
[`git.abort()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md)
backs out of it.

None of these resolve conflicts for you. If Git cannot combine changes
automatically, easygit stops, lists the files, and explains how to
continue
([`git.continue()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md))
or go back
([`git.abort()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md)).

## Merge or rebase?

Both combine two lines of work. A **merge** keeps both histories exactly
as they happened and adds one extra "merge commit" where they meet:
nothing is rewritten, so it is always safe. A **rebase** picks your
commits up and sets them down again on top of the other work, so the
history reads as one straight line. That is tidier, but your commits get
new ids, so only rebase commits you have not shared yet. When in doubt,
merge.

## Fast-forwarding

When your branch has nothing the other branch lacks, there is nothing to
combine: Git just moves your branch forward to the other branch's tip.
That is a *fast-forward*, and it is what `git.merge()` does by default
whenever it can. Use `ff = "only"` to refuse anything but a
fast-forward, or `ff = "never"` to always record a merge commit.

## See also

[`git.continue()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md)
and
[`git.abort()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md)
to finish or abandon a merge or rebase that stopped on conflicts, and
[`git.undo()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
to take back one that finished.

Other branching:
[`git.branch()`](https://andrew-farrey.github.io/easygit/reference/git.branch.md),
[`git.branch_delete_remote()`](https://andrew-farrey.github.io/easygit/reference/git.branch_delete_remote.md),
[`git.cherry()`](https://andrew-farrey.github.io/easygit/reference/git.cherry.md),
[`git.continue()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md),
[`git.resolve()`](https://andrew-farrey.github.io/easygit/reference/git.resolve.md)

## Examples

``` r
repo <- git.sandbox()
git.branch_new("feature", repo = repo)
#> ✔ Created and switched to feature.
writeLines("new idea", file.path(repo, "idea.txt"))
git.commit("Add an idea", repo = repo)
#> ✔ Committed 3feee98 on your computer: Add an idea (1 file)
#> ℹ This repository has no remote yet, so it only exists on this computer.
git.switch("main", repo = repo)
#> ✔ Switched to main.
git.merge("feature", repo = repo)
#> ℹ Merging feature into main: 1 new commit, as a fast-forward (your branch just moves forward, with no new merge commit).
#> • 3feee98 Add an idea
#> Performing fast-forward merge, no commit needed
#> ✔ Merged feature into main.
#> ℹ This is saved on your computer only. Run `git.push()` to share it. Changed your mind? `git.undo()` moves your branch back to where it was before.

# On a branch that has fallen behind the server's main branch:
# git.update()
```
