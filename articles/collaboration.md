# Branches, Merging and Working with a Team

Working alone,
[`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
and
[`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
get you a long way. This guide covers the situations that come with
other people, and with trying ideas without breaking what already works.

## Branches: Try Things Safely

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
#> ✔ Committed 188acf1 on your computer: Draft new figure (1 file)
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
#> ℹ Merging new-figure into main: 1 new commit, as a fast-forward (your branch just moves forward, with no new merge commit).
#> • 188acf1 Draft new figure
#> Performing fast-forward merge, no commit needed
#> ✔ Merged new-figure into main.
#> ℹ This is saved on your computer only. Run `git.push()` to share it. Changed your mind? `git.undo()` moves your branch back to where it was before.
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

## Working with Teammates

Your teammate pushes some work:

``` r

writeLines("# Notes from Grace", file.path(teammate, "notes.md"))
git.commit_push("Add notes", repo = teammate)
#> ✔ Committed 7f28052 on your computer: Add notes (1 file)
#> ℹ Pushing 1 commit to origin/main:
#> • 7f28052 Add notes
#> ✔ Pushed to origin/main. Your commits are now shared.
```

You can look without changing anything.
[`git.fetch()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
checks the remote:

``` r

git.fetch()
#> ℹ 1 new commit waiting on origin. Run `git.pull()` to bring it in.
git.status()
#> Repository: /tmp/RtmpNiotze/easygit-sandbox-1e1068b514a2
#> Branch: main
#> ⚠ Diverged from origin/main: 1 local commit not pushed, 1 new on the remote. Run `git.push()` or `git.pull()` to combine them.
#> 
#> ✔ Nothing to commit. Your working folder is clean.
```

Then bring it in:

``` r

git.pull()
#> ! Your branch and the remote have both moved on (1 local, 1 remote commit). easygit will not combine them silently.
#> ℹ To combine them with a merge commit: `git.pull(merge = TRUE)`
#> ℹ To replay your commits on top of the remote's: `git.pull(rebase = TRUE)`
#> ℹ To see what is coming first: `git.history(branch = "origin/main")`
```

### When You Both Changed Things

This is the most common “serious” snag in shared work. You make a
commit, but while you were busy your teammate (or a CI job, or you on
another computer) pushed to the same branch. Your copy and the remote
have **diverged**: each has commits the other lacks.

``` r

writeLines("# My notes", "mine.md")
git.commit("Add my notes")
#> ✔ Committed 5e4020b on your computer: Add my notes (1 file)
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.

writeLines("# More from Grace", file.path(teammate, "more.md"))
git.commit_push("Add more notes", repo = teammate)
#> ✔ Committed 9b6f6e1 on your computer: Add more notes (1 file)
#> ℹ Pushing 1 commit to origin/main:
#> • 9b6f6e1 Add more notes
#> ✔ Pushed to origin/main. Your commits are now shared.
```

Pushing now would overwrite their work, so Git refuses. When you are
working at the console, easygit does not just refuse: it shows you both
sides, asks how you want to combine them, does it, and pushes, all from
the one
[`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
(or
[`git.commit_push()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)).
In a script, where nobody can be asked, it stops and tells you your
options instead:

``` r

try(git.push())
#> Error in git.push() : 
#>   The remote has 2 commits you don't have yet, so pushing would overwrite
#> them.
#> ℹ Run `git.pull()` first, then `git.push()` again.
#> ℹ Or let easygit combine them for you: `git.push(if_behind = "rebase")` or
#>   `git.push(if_behind = "merge")`.
```

There are two ways to combine the work:

- A **merge** keeps both histories exactly as they happened and adds one
  merge commit where they meet. Nothing is rewritten, so it is always
  safe.
- A **rebase** picks up your unpushed commits and sets them down again
  on top of your teammate’s, so the history stays a straight line. Your
  commits get new ids, which is fine while nobody else has them yet.

When in doubt, merge. To choose in advance (handy in scripts), name it:

``` r

git.push(if_behind = "merge")
#> Merged origin/main into main
#> ℹ Pushing 3 commits to origin/main:
#> • b39d330 Merged origin/main into main
#> • 5e4020b Add my notes
#> • 188acf1 Draft new figure
#> ✔ Pushed to origin/main. Your commits are now shared.
```

The same choice exists on the pull side, if you would rather bring their
work in first and push afterwards:

``` r

git.pull(merge = TRUE)    # combine with a merge commit
git.pull(rebase = TRUE)   # replay your commits on top of theirs
```

If you regret it,
[`git.undo()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
takes the merge or rebase back; see
[`vignette("undo")`](https://andrew-farrey.github.io/easygit/articles/undo.md).

## Conflicts

A **conflict** happens when two people change the same lines. Git cannot
know which version you want, so it stops. easygit never picks for you.

First you publish a title. Your teammate pulls it and changes the same
line:

``` r

writeLines("The title is mine", "title.txt")
git.commit_push("Add a title")
#> ✔ Committed 6db02d8 on your computer: Add a title (1 file)
#> ℹ Pushing 1 commit to origin/main:
#> • 6db02d8 Add a title
#> ✔ Pushed to origin/main. Your commits are now shared.

git.pull(repo = teammate)
#> Performing fast-forward merge, no commit needed
#> ✔ Pulled 4 new commits from origin/main.
writeLines("The title is Grace's", file.path(teammate, "title.txt"))
git.commit_push("Edit the title", repo = teammate)
#> ✔ Committed f2ac958 on your computer: Edit the title (1 file)
#> ℹ Pushing 1 commit to origin/main:
#> • f2ac958 Edit the title
#> ✔ Pushed to origin/main. Your commits are now shared.
```

Meanwhile, without pulling, you change that same line yourself and then
try to push. easygit combines the two lines of work, and stops at the
conflict:

``` r

writeLines("The title is definitely mine", "title.txt")
git.commit("Change the title again")
#> ✔ Committed 0e642cd on your computer: Change the title again (1 file)
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.
git.push(if_behind = "merge")
#> Merge has resulted in merge conflict(s).
#> ✖ Git found conflicts in 1 file. Nothing was resolved for you.
#> ✖ title.txt
#> ℹ Pick which version to keep, one clash at a time: `git.resolve()`.
#>   (`git.conflict_view()` shows them side by side first.)
#> ℹ Or open each file, look for `<<<<<<<` markers, keep what you want and delete
#>   the marker lines, then `git.stage()` or `git.add()` it.
#> ℹ Finish the merge with `git.continue()`, or go back to how things were with
#>   `git.abort()`.
#> ℹ Your push is waiting. Once the conflicts are sorted out and `git.continue()` has finished, run `git.push()`.
```

[`git.status()`](https://andrew-farrey.github.io/easygit/reference/git.status.md)
now tells you a merge is waiting for you, and
[`git.conflicts()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md)
lists exactly which files are in conflict:

``` r

git.conflicts()
#> # A tibble: 1 × 3
#>   ancestor  our       their    
#>   <chr>     <chr>     <chr>    
#> 1 title.txt title.txt title.txt
```

You have two choices.

1.  **Resolve it.** Run
    [`git.resolve()`](https://andrew-farrey.github.io/easygit/reference/git.resolve.md).
    For each spot where the two versions clash it shows both and asks
    whether to keep yours, keep theirs, keep both, or edit the file
    yourself.
    ([`git.conflict_view()`](https://andrew-farrey.github.io/easygit/reference/git.resolve.md)
    first lays them out side by side in the Viewer pane.) It stages the
    result, and you finish with
    [`git.continue()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md)
    and push. To settle everything one way without questions, use
    `git.resolve("mine")`, `"theirs"` or `"both"`. You can also do it by
    hand: between the `<<<<<<<` and `>>>>>>>` markers are both versions,
    so edit the file to hold exactly what you want, delete the marker
    lines, and run `git.stage("title.txt")` or `git.add("title.txt")`.
    (If you forget to delete the markers,
    [`git.continue()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md)
    notices and stops.)
2.  **Back out.**
    [`git.abort()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md)
    returns everything to how it was before you started. Nothing is
    lost.

Here is the first choice, settled without questions by keeping both
lines:

``` r

git.resolve("both")
#> ✔ title.txt: 1 clash settled (both).
#> ✔ Settled 1 file and staged it.
#> ℹ Every conflict is settled. Run `git.continue()` to finish, or `git.abort()` to go back.
git.continue()
#> ✔ Merge finished.
#> ℹ This is saved on your computer only. Run `git.push()` to share it. Changed your mind? `git.undo()` moves your branch back to where it was before.
git.push()
#> ℹ Pushing 2 commits to origin/main:
#> • b9899ec Merged origin/main into main
#> • 0e642cd Change the title again
#> ✔ Pushed to origin/main. Your commits are now shared.
```

The same two commands,
[`git.continue()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md)
and
[`git.abort()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md),
finish or abandon a rebase that hit a conflict. And to go back after the
fact, there is
[`git.undo()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md).

## Tidier History with Rebase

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

If your commits and the new ones touch different lines, a rebase simply
works. If they clash, easygit stops at the clash so you can fix it and
run
[`git.continue()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md),
or give up with
[`git.abort()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md).

If you are unsure, prefer a merge.

## Bring over one fix

Suppose `feature` contains a correction to a rate calculation and an
unfinished plot. You need the correction on `main` today. Compare the
two branches first. The first argument is the reference branch and the
second is the source. You can run the comparison from either branch.

``` r

changes <- git.cherry("main", "feature")
changes[!changes$equivalent, ]
```

A `+` means Git found no matching patch on the other side. A `-` means
it found the same change under another commit ID. Commits already in
both histories do not appear. If you are comparing with a teammate’s
branch, run
[`git.fetch()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
and use a name such as `"origin/feature"`.

Read the subjects and copy the ID of the correction. **The checked-out
branch receives the change**, regardless of the order you used above.

``` r

git.switch("main")
git.cherry_pick("a1b2c3d") # Replace with the ID of the correction
git.history()
```

Review the destination and changed files before confirming. Passing
`"feature"` would pick its latest commit, which might be the plot. If
the fix relies on earlier work, inspect those commits too. Apply any
prerequisites first, one at a time. Run your tests before sharing with
[`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md).
A clean application alone cannot tell you whether the calculation still
works.

If Git stops, use
[`git.conflicts()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md),
resolve and stage each file, then run
[`git.continue()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md).
If the change is already present, Git may pause with an empty patch. Use
[`git.abort()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md)
to return to the state before the pick. Once the pick has committed, use
[`git.revert()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
with the new local commit ID to undo it.

## Fast-Forwards

Sometimes there is nothing to combine. If you have no new commits of
your own, Git simply moves your branch forward to the other branch’s
tip, a **fast-forward**.
[`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
and
[`git.merge()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md)
do this by default whenever they can. You can insist on it, or forbid
it:

``` r

git.merge("idea", ff = "only")    # refuse unless it can fast-forward
git.merge("idea", ff = "never")   # always record a merge commit
```

## Setting Work Aside

You are mid-edit and need to pull or switch branches. Stash your
unfinished work, then bring it back.

``` r

writeLines("half-written idea", "title.txt")
git.stash("half-written")
#> ✔ Shelved your changes. Your folder now matches the last commit.
#> ℹ Your edits are saved, not deleted. Bring them back with `git.stash_pop()`, or see the shelf with `git.stash_list()`.
git.stash_list()
#> ℹ 1 stash on the shelf. index 0 is the newest. Put one back into your files with `git.stash_pop(index = 0)`, or throw one away for good with `git.stash_drop(index = 0)`.
#> # A tibble: 1 × 3
#>   index message               oid                                     
#>   <int> <chr>                 <chr>                                   
#> 1     0 On main: half-written 3aacc5d56c55777fb33fbf51ab07ef028ea4a767
git.stash_pop()
#> ✔ Brought your stashed changes back.
#> ℹ The edits are in your files again, and that stash is no longer on the shelf.
```

A stash holds edits to files Git already tracks. To shelve brand-new
files too, add `untracked = TRUE`:

``` r

writeLines("a brand-new idea", "idea.txt")
git.stash("with a new file", untracked = TRUE)
#> ✔ Shelved your changes. Your folder now matches the last commit.
#> ℹ Your edits are saved, not deleted. Bring them back with `git.stash_pop()`, or see the shelf with `git.stash_list()`.
git.stash_list()
#> ℹ 1 stash on the shelf. index 0 is the newest. Put one back into your files with `git.stash_pop(index = 0)`, or throw one away for good with `git.stash_drop(index = 0)`.
#> # A tibble: 1 × 3
#>   index message                  oid                                     
#>   <int> <chr>                    <chr>                                   
#> 1     0 On main: with a new file 07c04a1eb52131fb5c44300fd8ac1d3631146746
git.stash_pop()
#> ✔ Brought your stashed changes back.
#> ℹ The edits are in your files again, and that stash is no longer on the shelf.
```

Stashes pile up like plates: `git.stash_pop(index = 1)` brings back the
second newest, and
[`git.stash_drop()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md)
discards one for good (it asks first, because nothing can bring it
back).

## Quick Reference

| Situation | Command |
|----|----|
| Start an idea | `git.branch_new("idea")` |
| Move between ideas | `git.switch("name")` |
| See what exists | `git.branch(remote = TRUE)` |
| Bring a branch in | `git.merge("idea")` |
| Compare patches | `git.cherry("main", "idea")` |
| Copy one commit onto this branch | `git.cherry_pick("a1b2c3d")` |
| Check for teammates’ work | [`git.fetch()`](https://andrew-farrey.github.io/easygit/reference/git.push.md) |
| Get it | [`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md); `git.pull(merge = TRUE)` or `git.pull(rebase = TRUE)` if you diverged |
| Push when they pushed first | [`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md) offers to combine, then pushes |
| A merge or rebase hit conflicts | [`git.conflicts()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md), [`git.resolve()`](https://andrew-farrey.github.io/easygit/reference/git.resolve.md), then [`git.continue()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md) (or [`git.abort()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md)) |
| Tidy history | [`git.rebase()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md) |
| Take a step back | [`git.undo()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md), [`git.revert()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md) (see [`vignette("undo")`](https://andrew-farrey.github.io/easygit/articles/undo.md)) |
| Shelve unfinished work | [`git.stash()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md) / [`git.stash_pop()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md); [`git.stash_list()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md) and [`git.stash_drop()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md) manage the shelf |
