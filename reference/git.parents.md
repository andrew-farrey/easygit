# Inspect a commit's parents and compare their changes

Each row shows what changed **from that parent to the selected commit**.
Use the row's parent number as the baseline for
[`git.cherry_pick()`](https://andrew-farrey.github.io/easygit/reference/git.cherry.md).

## Usage

``` r
git.parents(commit = "HEAD", repo = ".")
```

## Arguments

- commit:

  One commit ID, tag, branch or revision. Defaults to `"HEAD"`.

- repo:

  Path inside the local repository.

## Value

Invisibly, a tibble in Git's parent order. `parent` is the one-based
integer position, `commit` is the full parent ID and `subject` is its
first message line. `files_changed`, `additions` and `deletions` are
integer counts. An initial commit has zero rows, an ordinary commit has
one and a merge has two or more.

## Details

Git records parents in order. For a typical merge, parent 1 was the tip
of the checked-out branch and parent 2 was the tip being merged into it.
The numbers describe the original merge, regardless of your current
branch. Inspect the subjects and changes before choosing a baseline.

Counts compare each parent's tree with the final tree, including manual
conflict resolutions. Binary files count toward files changed but do not
contribute line counts. Git detects renames. Counts describe the source
patch, which may apply differently on another branch.

## See also

[`git.history()`](https://andrew-farrey.github.io/easygit/reference/git.history.md),
[`git.cherry_pick()`](https://andrew-farrey.github.io/easygit/reference/git.cherry.md)

## Examples

``` r
if (nzchar(Sys.which("git"))) {
  repo <- git.sandbox()
  git.branch_new("fix", repo = repo)
  writeLines("units <- 'per person'", file.path(repo, "units.R"))
  git.commit("Label units", repo = repo)
  git.switch("main", repo = repo)
  git.merge("fix", ff = "never", repo = repo)
  parents <- git.parents(repo = repo)
  parents$commit
}
#> ✔ Created and switched to fix.
#> ✔ Committed 7e1e5eb on your computer: Label units (1 file)
#> ℹ This repository has no remote yet, so it only exists on this computer.
#> ✔ Switched to main.
#> ℹ Merging fix into main: 1 new commit, as a merge commit.
#> • 7e1e5eb Label units
#> ✔ Merged fix into main.
#> ℹ This is saved on your computer only. Run `git.push()` to share it. Changed your mind? `git.undo()` moves your branch back to where it was before.
#> 
#> ── Parents of b725de1 Merge branch 'fix' ──
#> 
#> Changes from each parent to b725de1
#> 1. 9adde4d  Start the practice project  (files changed: 1, +1 -0)
#> 2. 7e1e5eb  Label units  (files changed: 0, +0 -0)
#> [1] "9adde4d2abf58872435731d0124cc305945ba46f"
#> [2] "7e1e5eb67e17943b7bb99f3a9f1e75d9af6df38e"
```
