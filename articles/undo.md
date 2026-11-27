# Taking things back: undo, revert and reset

Everyone saves the wrong file, commits too soon, or pulls in something
they did not expect. Git is built so that almost none of this is
permanent, and easygit puts the safety net within reach. This guide
covers the four commands, and how to pick between them.

| What happened | Run |
|----|----|
| I committed, and have not pushed yet | [`git.undo()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md) |
| I pulled, merged or rebased, and regret it | [`git.undo()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md) |
| I pushed a commit that should not be there | [`git.revert()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md) |
| I want the branch back at an earlier commit | [`git.reset()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md) |
| I cannot find work that seems to have vanished | [`git.reflog()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md) |
| I have not committed yet, and want my edits gone | [`git.discard()`](https://andrew-farrey.github.io/easygit/reference/git.discard.md) |

## Undo the last thing you did

Suppose you commit a scratch file by mistake:

``` r

writeLines("scratch <- 1", "scratch.R")
git.commit("Add analysis")
#> ✔ Committed 9a66731 on your computer: Add analysis (1 file)
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.
```

[`git.undo()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
takes the commit back. It shows you what it will do and asks first (here
`confirm = FALSE` skips the question so the guide can run on its own):

``` r

git.undo(confirm = FALSE)
#> ✔ Undone. main is back at `f3be07a`.
#> ℹ The changes from that commit are staged in your working folder. Commit them again with `git.commit()`, or look with `git.status()`.
```

The commit is gone, but your work is not: the file is still there,
staged and ready to commit again, perhaps without the scratch file this
time.

``` r

git.status()
#> Repository: /tmp/Rtmpr6qde4/easygit-sandbox-1e9577be161a
#> Branch: main
#> ✔ Up to date with origin/main.
#> 
#> Ready to commit (staged):
#>   new       scratch.R
#> 
#> Next: `git.commit("describe what you did")`
```

Commit it again, with a better message this time:

``` r

git.commit_push("Add scratch notes")
#> ✔ Committed 02d54cf on your computer: Add scratch notes (1 file)
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.
#> ℹ Pushing 1 commit to origin/main:
#> • 02d54cf Add scratch notes
#> ✔ Pushed to origin/main. Your commits are now shared.
```

[`git.undo()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
takes back whichever step you took last: a commit, a
[`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md),
a
[`git.merge()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md)
or a
[`git.rebase()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md).
After undoing a pull, merge or rebase, running
[`git.undo()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
again redoes it. After undoing a commit, you redo it by committing
again.

### What `git.undo()` will not do

- **It will not take back something you have already pushed.** Once a
  commit is on the server, other people may have built on it, and
  rewriting it would leave your copy disagreeing with theirs. easygit
  says so and points to
  [`git.revert()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md).
- **It will not run over unsaved edits.** For a pull, merge or rebase it
  needs a tidy working folder, because going back would overwrite them.
  Commit them
  ([`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md))
  or shelve them
  ([`git.stash()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md))
  first.
- **It does not undo switching branches.** Use
  [`git.switch()`](https://andrew-farrey.github.io/easygit/reference/git.branch.md)
  to go back.

## Take back something you already pushed

[`git.revert()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
adds a **new** commit that cancels an earlier one. The earlier commit
stays in the history, so nobody’s copy is disturbed, and you push the
reversal like any other commit. It is the safe way to take back shared
work.

``` r

writeLines("mistake <- TRUE", "mistake.R")
git.commit_push("Add a file we did not need")
#> ✔ Committed 8ef4973 on your computer: Add a file we did not need (1 file)
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.
#> ℹ Pushing 1 commit to origin/main:
#> • 8ef4973 Add a file we did not need
#> ✔ Pushed to origin/main. Your commits are now shared.
writeLines("fine <- TRUE", "fine.R")
git.commit_push("Add a good file")
#> ✔ Committed 8e6bfe3 on your computer: Add a good file (1 file)
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.
#> ℹ Pushing 1 commit to origin/main:
#> • 8e6bfe3 Add a good file
#> ✔ Pushed to origin/main. Your commits are now shared.
git.history(n = 3)
#> 8e6bfe3  just now      Easy Git          Add a good file
#> 8ef4973  just now      Easy Git          Add a file we did not need
#> 02d54cf  just now      Easy Git          Add scratch notes
```

Give
[`git.revert()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
the id of the commit to cancel (from
[`git.history()`](https://andrew-farrey.github.io/easygit/reference/git.history.md)):

``` r

bad <- git.history(n = 3)$commit[2]
git.revert(bad, confirm = FALSE)
#> ✔ Added a commit that cancels out `8ef4973`.
#> ℹ It is saved on your computer only. Run `git.push()` to share it.
file.exists("mistake.R")
#> [1] FALSE
git.push()
#> ℹ Pushing 1 commit to origin/main:
#> • 66a9034 Revert "Add a file we did not need"
#> ✔ Pushed to origin/main. Your commits are now shared.
```

If later commits changed the same lines, easygit stops and helps you fix
the conflict
([`git.continue()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md))
or give up
([`git.abort()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md)).

## Move the branch back: `git.reset()`

[`git.reset()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
moves your branch to an earlier commit. Name where with an id, a branch
name, or `"HEAD~1"` (one commit back), `"HEAD~2"`, and so on. It is the
sharp tool, so pick the strength with `mode`:

| `mode` | The commits you move past… |
|----|----|
| `"soft"` (default) | disappear from the history, but their changes stay **staged** |
| `"mixed"` | disappear, and their changes stay in your files, **unstaged** |
| `"hard"` | disappear, and their changes are **thrown away** (asks twice) |

``` r

writeLines("draft <- 1", "draft.R")
git.commit("A draft I will rethink")
#> ✔ Committed 8f31c17 on your computer: A draft I will rethink (1 file)
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.
git.reset("HEAD~1", confirm = FALSE)
#> ✔ The branch is now at `66a9034`.
#> ℹ The commits you moved past are not deleted. `git.undo()` puts things back; `git.reflog()` lists them.
git.status()
#> Repository: /tmp/Rtmpr6qde4/easygit-sandbox-1e9577be161a
#> Branch: main
#> ✔ Up to date with origin/main.
#> 
#> Ready to commit (staged):
#>   new       draft.R
#> 
#> Next: `git.commit("describe what you did")`
```

A hard reset is the one that can lose uncommitted edits, so easygit
lists what will be lost and makes you type `I understand`. Even then,
the commits it moved past are still recoverable (see below).

## Find lost work: `git.reflog()`

Git keeps a private diary of every place your branch has been, for about
three months.
[`git.reflog()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
shows it, newest first:

``` r

git.reflog(n = 6)
#> Where your branch has been (newest first):
#> HEAD@{0}  66a9034 just now    moved the branch (reset): moving to 66a9034
#> HEAD@{1}  8f31c17 just now    saved a commit: A draft I will rethink
#> HEAD@{2}  66a9034 just now    saved a commit: Revert "Add a file we did not need"
#> HEAD@{3}  8e6bfe3 just now    saved a commit: Add a good file
#> HEAD@{4}  8ef4973 just now    saved a commit: Add a file we did not need
#> HEAD@{5}  02d54cf just now    saved a commit: Add scratch notes
#> Move back to any of these with git.reset("HEAD@{n}"). git.undo() steps back one.
```

If work seems to have vanished (an unwanted hard reset, a confusing
rebase), find the moment before it in the list. `HEAD@{n}` names that
moment, and you can go straight back to it:

``` r

git.reset("HEAD@{3}", mode = "hard")
```

## The one thing none of these can rescue

Edits you never committed. Git cannot return a file you changed and
discarded without ever saving it in a commit. That is why
[`git.discard()`](https://andrew-farrey.github.io/easygit/reference/git.discard.md)
asks before it acts, and why committing early and often (it costs
nothing, and
[`git.undo()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
is there if you change your mind) is the best habit you can build.
