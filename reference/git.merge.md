# Combine branches: merge and rebase

- `git.merge()` brings another branch's commits into the branch you are
  on.

- `git.merge_abort()` backs out of a merge that hit conflicts.

- `git.conflicts()` lists files that still have unresolved conflicts.

- `git.rebase()` replays your commits on top of another branch (by
  default the remote copy of your current branch). It produces a tidier
  history but *rewrites your commits*, so easygit asks first.

## Usage

``` r
git.merge(branch, squash = FALSE, repo = ".")

git.merge_abort(confirm = TRUE, repo = ".")

git.conflicts(repo = ".")

git.rebase(onto = NULL, confirm = TRUE, repo = ".")
```

## Arguments

- branch:

  Branch to merge into the current one.

- squash:

  Combine all of the branch's commits into one (staged, not yet
  committed).

- repo:

  Path to the repository.

- confirm:

  Set to `FALSE` to skip confirmation questions (scripts).

- onto:

  Branch to rebase on. `NULL` uses the upstream of the current branch.

## Value

`git.merge()` invisibly returns `TRUE` for a clean merge and `FALSE` if
it stopped on conflicts. `git.conflicts()` returns a tibble of
conflicting files. `git.rebase()` invisibly returns the number of
commits replayed.

## Details

None of these resolve conflicts for you. If Git cannot combine changes
automatically, easygit stops, lists the files, and explains how to
continue or go back.

## See also

Other branching:
[`git.branch()`](https://andrew-farrey.github.io/easygit/reference/git.branch.md)

## Examples

``` r
repo <- git.sandbox()
git.branch_new("feature", repo = repo)
#> ✔ Created and switched to feature.
writeLines("new idea", file.path(repo, "idea.txt"))
git.commit("Add an idea", repo = repo)
#> ✔ Committed e73b582 on your computer: Add an idea (1 file)
#> ℹ This repository has no remote yet, so it only exists on this computer.
git.switch("main", repo = repo)
#> ✔ Switched to main.
git.merge("feature", repo = repo)
#> ℹ Merging feature into main: 1 new commit, as a simple fast-forward.
#> • e73b582 Add an idea
#> Performing fast-forward merge, no commit needed
#> ✔ Merged feature into main.
#> ℹ This is saved on your computer only. Run `git.push()` to share it.
```
