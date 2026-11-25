# Branches, merging and working with a team

Working alone,
[`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
and
[`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
get you a long way. This guide covers the situations that come with
other people, and with trying ideas without breaking what already works.

## Branches: try things safely

A **branch** is a parallel copy of your work. Your main line is usually
called `main`. Start a branch for each idea, finish it, then merge it
back.

``` r

git.branch_new("new-figure")
#> ✔ Created and switched to new-figure.
git.branch()
#> * new-figure (local only)
#>   main                     -> origin/main
```

You are now on `new-figure`. Work as normal:

``` r

writeLines("plot(mtcars$mpg)", "figure.R")
git.commit("Draft new figure")
#> ✔ Committed 8c2a96c on your computer: Draft new figure (1 file)
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.
```

Go back to `main`. The figure is gone, because it belongs to the other
branch:

``` r

git.switch("main")
#> ✔ Switched to main.
file.exists("figure.R")
#> [1] FALSE
```

Satisfied with the idea? Bring it in:

``` r

git.merge("new-figure")
#> ℹ Merging new-figure into main: 1 new commit, as a simple fast-forward.
#> • 8c2a96c Draft new figure
#> Performing fast-forward merge, no commit needed
#> ✔ Merged new-figure into main.
#> ℹ This is saved on your computer only. Run `git.push()` to share it.
file.exists("figure.R")
#> [1] TRUE
```

easygit previews what is coming (how many commits, and whether it is a
simple fast-forward or a merge commit) before it merges. The merge is
saved locally; push it when you are ready.

Finished with the branch? Delete it. It was merged, so a single yes is
enough:

``` r

git.branch_delete("new-figure")
```

If a branch has work that is **not** merged, easygit refuses unless you
use `force = TRUE`, and then asks twice, because that work would be
lost.

## Working with teammates

Your teammate pushes some work:

``` r

writeLines("# Notes from Grace", file.path(teammate, "notes.md"))
git.commit_push("Add notes", repo = teammate)
#> ✔ Committed d012e0f on your computer: Add notes (1 file)
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.
#> ℹ Pushing 1 commit to origin/main:
#> • d012e0f Add notes
#> ✔ Pushed to origin/main. Your commits are now shared.
```

You can look without changing anything.
[`git.fetch()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
checks the remote:

``` r

git.fetch()
#> ℹ 1 new commit waiting on origin. Run `git.pull()` to bring it in.
git.status()
#> Repository: /tmp/RtmpG6da5n/easygit-sandbox-1bca60c12e9f
#> Branch: main
#> ⚠ Diverged from origin/main: 1 local commit not pushed, 1 new on the remote. Run `git.pull()`.
#> 
#> ✔ Nothing to commit. Your working folder is clean.
```

Then bring it in:

``` r

git.pull()
#> ! Your branch and the remote have both moved on (1 local, 1 remote commit). easygit will not merge them silently.
#> ℹ To combine them with a merge commit: `git.pull(merge = TRUE)`
#> ℹ To replay your commits on top of the remote's: `git.rebase()`
#> ℹ To see what is coming first: `git.history(branch = "origin/main")`
```

### When you both changed things

Suppose you make a commit while your teammate pushes another.

``` r

writeLines("# My notes", "mine.md")
git.commit("Add my notes")
#> ✔ Committed 7eabe2f on your computer: Add my notes (1 file)
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.

writeLines("# More from Grace", file.path(teammate, "more.md"))
git.commit_push("Add more notes", repo = teammate)
#> ✔ Committed 4706286 on your computer: Add more notes (1 file)
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.
#> ℹ Pushing 1 commit to origin/main:
#> • 4706286 Add more notes
#> ✔ Pushed to origin/main. Your commits are now shared.
```

Pushing now would overwrite their work, so easygit refuses and says what
to do:

``` r

git.push()
#> Error in `git.push()`:
#> ! The remote has 2 commits you don't have yet, so pushing would
#>   overwrite them.
#> ℹ Run `git.pull()` first, then `git.push()` again.
```

[`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
will not silently merge two lines of history either. It explains the
options:

``` r

git.pull()
#> ! Your branch and the remote have both moved on (2 local, 2 remote commits). easygit will not merge them silently.
#> ℹ To combine them with a merge commit: `git.pull(merge = TRUE)`
#> ℹ To replay your commits on top of the remote's: `git.rebase()`
#> ℹ To see what is coming first: `git.history(branch = "origin/main")`
```

When you are happy for Git to combine them with a merge commit:

``` r

git.pull(merge = TRUE)
#> Merged origin/main into main
#> ✔ Pulled 2 new commits from origin/main.
git.push()
#> ℹ Pushing 3 commits to origin/main:
#> • f6acff2 Merged origin/main into main
#> • 7eabe2f Add my notes
#> • 8c2a96c Draft new figure
#> ✔ Pushed to origin/main. Your commits are now shared.
```

## Conflicts

A **conflict** happens when two people change the same lines. Git cannot
know which version you want, so it stops. easygit never picks for you.

First you publish a title. Your teammate pulls it and changes the same
line:

``` r

writeLines("The title is mine", "title.txt")
git.commit_push("Add a title")
#> ✔ Committed 6ff0c10 on your computer: Add a title (1 file)
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.
#> ℹ Pushing 1 commit to origin/main:
#> • 6ff0c10 Add a title
#> ✔ Pushed to origin/main. Your commits are now shared.

git.pull(repo = teammate)
#> Performing fast-forward merge, no commit needed
#> ✔ Pulled 4 new commits from origin/main.
writeLines("The title is Grace's", file.path(teammate, "title.txt"))
git.commit_push("Edit the title", repo = teammate)
#> ✔ Committed 6c5cf6a on your computer: Edit the title (1 file)
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.
#> ℹ Pushing 1 commit to origin/main:
#> • 6c5cf6a Edit the title
#> ✔ Pushed to origin/main. Your commits are now shared.
```

Meanwhile, without pulling, you change that same line yourself and then
pull:

``` r

writeLines("The title is definitely mine", "title.txt")
git.commit("Change the title again")
#> ✔ Committed 7b40c85 on your computer: Change the title again (1 file)
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.
git.pull(merge = TRUE)
#> Merge has resulted in merge conflict(s).
#> ✖ Git found conflicts in 1 file. Nothing was resolved for you.
#> ✖ title.txt
#> ℹ Open each file, look for `<<<<<<<` markers, and keep the version you want.
#> ℹ Then run `git.add()` and `git.commit("Resolve conflicts")`.
#> ℹ Or go back to how things were with `git.merge_abort()`.
```

To see exactly which files are in conflict:

``` r

git.conflicts()
#> # A tibble: 1 × 3
#>   ancestor  our       their    
#>   <chr>     <chr>     <chr>    
#> 1 title.txt title.txt title.txt
```

You have two choices.

1.  **Resolve it.** Open the file. Between the `<<<<<<<` and `>>>>>>>`
    markers are both versions; keep what you want and delete the
    markers. Then run `git.add("title.txt")` and
    `git.commit("Resolve title conflict")`.
2.  **Back out.**
    [`git.merge_abort()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md)
    returns everything to how it was before you started the merge.
    Nothing is lost.

``` r

git.merge_abort(confirm = FALSE)
#> ✔ Merge abandoned. Your branch is back to how it was before.
git.status()
#> Repository: /tmp/RtmpG6da5n/easygit-sandbox-1bca60c12e9f
#> Branch: main
#> ⚠ Diverged from origin/main: 1 local commit not pushed, 1 new on the remote. Run `git.pull()`.
#> 
#> ✔ Nothing to commit. Your working folder is clean.
```

## Tidier history with rebase

Instead of a merge commit,
[`git.rebase()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md)
replays *your* commits on top of the latest remote work, giving a
straight line of history. Because it creates new copies of your commits,
easygit asks first, and asks twice if some of the commits are already on
the remote (you would then need a force push, which rewrites shared
history).

``` r

git.rebase()          # onto your branch's remote copy
git.rebase("main")    # onto another branch
```

If you are unsure, prefer `git.pull(merge = TRUE)`.

## Setting work aside

You are mid-edit and need to pull or switch branches. Stash your
unfinished work, then bring it back.

``` r

writeLines("half-written idea", "title.txt")
git.stash("half-written")
#> ✔ Shelved your changes. Your folder now matches the last commit.
#> ℹ Bring them back with `git.stash_pop()`.
git.stash_list()
#> # A tibble: 1 × 3
#>   index message               oid                                     
#>   <int> <chr>                 <chr>                                   
#> 1     0 On main: half-written 08f75519831e905af467c3ebd8ffc63c2a6d2b2c
git.stash_pop()
#> ✔ Brought your stashed changes back.
```

## Quick reference

| Situation | Command |
|----|----|
| Start an idea | `git.branch_new("idea")` |
| Move between ideas | `git.switch("name")` |
| See what exists | `git.branch(remote = TRUE)` |
| Bring a branch in | `git.merge("idea")` |
| Check for teammates’ work | [`git.fetch()`](https://andrew-farrey.github.io/easygit/reference/git.push.md) |
| Get it | [`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md) or `git.pull(merge = TRUE)` |
| A merge hit conflicts | [`git.conflicts()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md), then fix or [`git.merge_abort()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md) |
| Tidy history | [`git.rebase()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md) |
| Shelve unfinished work | [`git.stash()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md) / [`git.stash_pop()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md) |
