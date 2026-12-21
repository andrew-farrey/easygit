# A typical workflow, start to finish (GitHub and GitLab)

This guide follows one piece of work from the first sign-in to a merged
change, on GitHub or on a GitLab server, including the awkward moments:
a file you deleted by mistake, a teammate who pushed first, a request
that cannot be merged. Every step says what to run and what you should
see.

If you are new to all of this, start with
[`vignette("easygit")`](https://andrew-farrey.github.io/easygit/articles/easygit.md),
which explains the handful of ideas. This guide assumes you know that a
*commit* saves a snapshot on your computer and a *push* shares it.

## The loop

Almost all routine work is the same loop:

1.  **Start fresh.**
    [`git.status()`](https://andrew-farrey.github.io/easygit/reference/git.status.md),
    then
    [`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md).
2.  **Make a branch** for the piece of work.
3.  **Change files**, and save snapshots as you go with
    [`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md).
4.  **Share the branch** with
    [`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md).
5.  **Open a request** for your team to review (a *pull request* on
    GitHub, a *merge request* on GitLab).
6.  **Merge it**, then **tidy up** and pull the result back.

Working on a branch means `main` always holds work that runs. Nothing
you do on a branch can break it.

| You say | GitHub says | GitLab says | easygit |
|----|----|----|----|
| a copy on the server | repository | project | `git.project_*()` |
| a request to merge | pull request | merge request | `git.mr_*()` (or `git.pr_*()`) |
| a collection of projects | organization | group, subgroup | `git.group_*()` |
| the automated checks | Actions run | pipeline | `git.ci.*()` |

The commands are the same on both. easygit reads the server from your
project’s remote, so you never say which one you mean.

## 0. Sign in once

Anything that talks to the server (creating a project, opening a
request, checking CI) needs a *personal access token*.
[`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
walks you through making one and saves it where both easygit and Git can
find it:

``` r

git.auth("github.com")             # GitHub
git.auth("git.mycompany.com")      # a company GitLab, or any other server
git.auth_check("git.mycompany.com")  # a checklist of what is set up, changing nothing
```

Run
[`git.auth_check()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
whenever something fails with a sign-in message: it shows which step is
missing and the command to fix it. The full story, including SSH keys,
`.Renviron`, and what to do on Posit Workbench, is in
[`vignette("authentication")`](https://andrew-farrey.github.io/easygit/articles/authentication.md).

## 1. Get a project to work in

There are three ways in, depending on where the work starts.

**The project already exists on the server.** Download it:

``` r

git.clone("https://github.com/acme/analysis.git")
git.clone("https://git.mycompany.com/lab/team/analysis.git")  # a GitLab subgroup path
```

**You have a folder and want it on the server.** Create the project and
upload in one step. Run this inside the folder (it must have at least
one commit):

``` r

git.project_new("analysis", host = "github.com", push = TRUE)
git.project_new("analysis", group = "lab/team", host = "git.mycompany.com", push = TRUE)
```

`group` is an organization on GitHub, or a group or subgroup path on
GitLab. Need a subgroup that does not exist yet? On GitLab:

``` r

git.group_list(host = "git.mycompany.com")                       # where can I work?
git.group_new("Field Team", parent = "lab", host = "git.mycompany.com")
```

GitHub has no subgroups, and github.com does not let a program create an
organization, so create one on the website and then use its name as
`group`.
[`?git.group_new`](https://andrew-farrey.github.io/easygit/reference/git.group_new.md)
explains the difference.

**You are starting from nothing.** Make a repository, save a first
snapshot, then decide later whether to put it on a server:

``` r

git.init()
git.commit("First commit")
```

The practice repository used by this guide is already set up, with a
local stand-in for the server.

## 2. Start each session

``` r

git.status()
#> Repository: /tmp/Rtmpc85dgd/easygit-sandbox-20ba5c0fbd94
#> Branch: main
#> ✔ Up to date with origin/main.
#> 
#> ✔ Nothing to commit. Your working folder is clean.
git.pull()
#> ✔ Already up to date.
```

[`git.status()`](https://andrew-farrey.github.io/easygit/reference/git.status.md)
says which branch you are on, whether you are ahead of or behind the
server, and what has changed.
[`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
brings in new work, but only when that is simple and safe; if you and a
teammate have both moved on, it stops and explains. If you have unsaved
edits you do not want to lose first, set them aside while you pull:

``` r

git.pull(stash = TRUE)   # shelves your edits, pulls, puts them back
```

## 3. Work on a branch

``` r

git.branch_new("tidy-analysis")
#> ✔ Created and switched to tidy-analysis.
git.branch()
#> * tidy-analysis (local only)
#>   main                     -> origin/main
```

Name it after the piece of work. You are now on `tidy-analysis`; `main`
is untouched.

## 4. Change files

Everything in this section happens in your project folder, with whatever
tools you like. easygit only watches what changed.

### Edit a file that already exists

``` r

writeLines(c("library(dplyr)", "mtcars |> count(cyl)"), "analysis.R")
git.commit("Add the analysis script")
#> ✔ Committed 4de41c0 on your computer: Add the analysis script (1 file)
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.

writeLines(c("library(dplyr)", "mtcars |> count(cyl, gear)"), "analysis.R")
git.status()
#> Repository: /tmp/Rtmpc85dgd/easygit-sandbox-20ba5c0fbd94
#> Branch: tidy-analysis
#> ℹ Local only: this branch has not been pushed. Run `git.push()` to publish it.
#> 
#> Changed, not staged:
#>   modified  analysis.R
#> 
#> Next: `git.commit("describe what you did")`
git.diff()
#> 1 file changed: +1 -1
#> 
#> diff --git a/analysis.R b/analysis.R
#> index 4065d07..46fad20 100644
#> --- a/analysis.R
#> +++ b/analysis.R
#> @@ -1,2 +1,2 @@
#>  library(dplyr)
#> -mtcars |> count(cyl)
#> +mtcars |> count(cyl, gear)
```

[`git.status()`](https://andrew-farrey.github.io/easygit/reference/git.status.md)
lists the file as modified, and
[`git.diff()`](https://andrew-farrey.github.io/easygit/reference/git.diff.md)
shows the lines that changed (it returns a tibble, so you can summarize
it). Save it:

``` r

git.commit("Count by gears as well")
#> ✔ Committed 36cdc65 on your computer: Count by gears as well (1 file)
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.
```

Small commits with clear messages are worth the extra second. Each one
is a point you can come back to.

### Add new files

A new file is listed as new, and
[`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
includes it with everything else that changed:

``` r

writeLines("# Notes", "notes.md")
writeLines("x <- 1", "scratch.R")
git.status()
#> Repository: /tmp/Rtmpc85dgd/easygit-sandbox-20ba5c0fbd94
#> Branch: tidy-analysis
#> ℹ Local only: this branch has not been pushed. Run `git.push()` to publish it.
#> 
#> New files (not tracked yet):
#>   new       notes.md
#>   new       scratch.R
#> 
#> Next: `git.commit("describe what you did")`
```

If you do not want everything in one commit, name the files. Only those
go in:

``` r

git.commit("Add notes", files = "notes.md")
#> ✔ Committed 022cf8b on your computer: Add notes (1 file)
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.
git.status()
#> Repository: /tmp/Rtmpc85dgd/easygit-sandbox-20ba5c0fbd94
#> Branch: tidy-analysis
#> ℹ Local only: this branch has not been pushed. Run `git.push()` to publish it.
#> 
#> New files (not tracked yet):
#>   new       scratch.R
#> 
#> Next: `git.commit("describe what you did")`
```

The file you left out is still waiting. Save it when you are ready:

``` r

git.commit("Add a scratch file")
#> ✔ Committed a2f8428 on your computer: Add a scratch file (1 file)
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.
```

### Stage files, then commit

Git saves work in two steps: *stage* the files you want, then commit
what is staged. **Staging is optional in easygit:**
[`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
does both steps for you, which is all most people need. When you want to
build a commit up in stages, easygit offers each step:

``` r

writeLines("a <- 1", "a.R")
writeLines("b <- 2", "b.R")
git.stage("a.R")
#> ✔ Staged 1 file for the next commit.
git.status()
#> Repository: /tmp/Rtmpc85dgd/easygit-sandbox-20ba5c0fbd94
#> Branch: tidy-analysis
#> ℹ Local only: this branch has not been pushed. Run `git.push()` to publish it.
#> 
#> Ready to commit (staged):
#>   new       a.R
#> 
#> New files (not tracked yet):
#>   new       b.R
#> 
#> Next: `git.commit("describe what you did")`
```

[`git.status()`](https://andrew-farrey.github.io/easygit/reference/git.status.md)
now lists `a.R` under “Ready to commit (staged)” and `b.R` as a new file
that is not staged. With anything staged,
[`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
saves only the staged files:

``` r

git.commit("Add a.R")
#> ✔ Committed e967a15 on your computer: Add a.R (1 file)
#> ℹ 1 other changed file was left out because you staged files by hand. Use `git.commit("...", all = TRUE)` to include everything.
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.
```

You can also name the files to commit, as in
`git.commit("Fix b", files = "b.R")`. Anything you had already staged
still goes into that commit, because staging is a promise that you meant
to save it, and easygit lists the files that came along so nothing slips
by. When you want `files` to mean exactly those files, use
`files_only = TRUE`. Then easygit refuses, before changing anything, if
some other file is staged, and tells you how to proceed. To make that
your rule for every session, put `options(easygit.files_only = TRUE)` in
your `.Rprofile`. A name that matches no changed file never commits
anything else.

Changed your mind about a staged file?
[`git.unstage()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
takes it back out of the next commit and leaves the file itself alone:

``` r

git.stage("b.R")
#> ✔ Staged 1 file for the next commit.
git.unstage("b.R")
#> ✔ Unstaged 1 file. Your edits are untouched.
git.status()
#> Repository: /tmp/Rtmpc85dgd/easygit-sandbox-20ba5c0fbd94
#> Branch: tidy-analysis
#> ℹ Local only: this branch has not been pushed. Run `git.push()` to publish it.
#> 
#> New files (not tracked yet):
#>   new       b.R
#> 
#> Next: `git.commit("describe what you did")`
git.commit("Add b.R")
#> ✔ Committed be105a8 on your computer: Add b.R (1 file)
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.
```

[`git.stage()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
or
[`git.add()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
with no files stages everything that changed (skipping files that look
like secrets), and
[`git.unstage()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
with no files unstages everything. easygit stages whole files; it cannot
stage part of a file. The two staging names are the same command;
[`git.add()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
is the name Git itself uses.

### Remove or rename a file

Delete or rename a file the normal way. Git notices:

``` r

file.rename("notes.md", "project-notes.md")
#> [1] TRUE
unlink("scratch.R")
git.status()
#> Repository: /tmp/Rtmpc85dgd/easygit-sandbox-20ba5c0fbd94
#> Branch: tidy-analysis
#> ℹ Local only: this branch has not been pushed. Run `git.push()` to publish it.
#> 
#> Changed, not staged:
#>   deleted   notes.md
#>   deleted   scratch.R
#> 
#> New files (not tracked yet):
#>   new       project-notes.md
#> 
#> Next: `git.commit("describe what you did")`
```

Commit the removal like any other change. Git recognizes a rename as a
file that disappeared and an identical one that appeared:

``` r

git.commit("Rename the notes, drop the scratch file")
#> ✔ Committed f543cb1 on your computer: Rename the notes, drop the scratch file (2 files)
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.
```

One trap: on Windows and macOS, changing only the capital letters of a
name (`notes.md` to `Notes.md`) can go unnoticed, because those systems
treat the two as the same file. Rename through a temporary name in two
steps instead.

Deleted the wrong file, and have not committed yet? Bring it back from
the last commit:

``` r

unlink("project-notes.md")
git.restore("project-notes.md", confirm = FALSE)
#> ✔ Restored project-notes.md from `f543cb1`. It shows as an edit now: review it with `git.diff()`, keep it with `git.commit()`.
file.exists("project-notes.md")
#> [1] TRUE
```

A file you deleted and *did* commit is still in the history. Fetch an
old version with `git.restore("file", from = "HEAD~2")`, using a commit
id from
[`git.history()`](https://andrew-farrey.github.io/easygit/reference/git.history.md),
a branch, or a tag.

### Keep some files out of Git

Large data, temporary output and anything private should never be
committed. List them once:

``` r

git.ignore(c("data/raw/", "*.log"), preset = "r")
#> ✔ Added 11 patterns to .gitignore: ".Rhistory", ".Rapp.history", ".RData", ".Rdata", ".Ruserdata", ".Rproj.user/", ".httr-oauth", ".Renviron", ".DS_Store", "data/raw/", and "*.log"
```

`preset = "r"` adds the usual R clutter. easygit also refuses to commit
files that look like secrets (`.Renviron`, `.env`, private keys,
anything with “token” or “password” in its name) unless you insist, and
says so when it skips one. Two limits: an ignore pattern does not affect
a file Git is *already* tracking, and a secret you committed before
using easygit is in the history for good. Rotate it, because removing
the file later does not erase the past.

### Take back a mistake before you share it

| What happened | Fix |
|----|----|
| Edited a file and want the old version back | `git.discard("file.R")` (asks first, cannot be undone) |
| Committed too soon; want to add to that commit | [`git.amend()`](https://andrew-farrey.github.io/easygit/reference/git.amend.md) (only before pushing) |
| Committed something you should not have | [`git.undo()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md) takes the commit back and keeps your files |
| Pushed something you should not have | [`git.revert()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md) makes a new commit that cancels it |
| Cannot find work that seems to have vanished | [`git.reflog()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md) |

[`vignette("undo")`](https://andrew-farrey.github.io/easygit/articles/undo.md)
covers each of these with examples.

## 5. Share the branch

``` r

git.push()
#> ℹ Publishing branch tidy-analysis to origin for the first time.
#> ✔ Pushed to origin/tidy-analysis. Your commits are now shared.
```

The first push of a branch publishes it, and easygit says so. Notice the
message: it separates *saved on your computer* from *shared with
others*. Use `git.commit_push("message")` to do both in one step.

If you start working before you made a branch and commit straight onto
`main`, and have not pushed yet,
[`git.undo()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
takes that commit back. Make the branch, then commit again.

## 6. Open a request, get it reviewed, merge it

This part needs a real server, so it is shown here, not run. The
commands are the same on GitHub and GitLab:

``` r

git.mr_new("Count cars by gears", description = "Adds the gear breakdown.")
git.mr()                          # the open requests, with their numbers
git.ci.status()                   # are the automated checks green?
git.ci.errors()                   # red? see why, fix it, push again
```

[`git.mr_new()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
asks first, because reviewers are notified. If the work is not finished,
open it as a draft:

``` r

git.mr_new("Count cars by gears", draft = TRUE)   # cannot be merged yet
git.mr_ready("Count cars by gears")               # when it is ready for review
```

A draft means “not ready for review yet”. Colleagues can look and CI
runs, but the server will not merge it until you run
[`git.mr_ready()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md).
Trying anyway gives a plain explanation that points to that command. If
you find a problem after marking it ready,
`git.mr_draft("Count cars by gears")` puts it back.

Reviewers answer on the server. Read what they said, and reply, without
leaving R:

``` r

git.mr_show("Count cars by gears")   # description, comments, notes on files
git.mr_comment("Count cars by gears", "Fixed the label; ready for another look.")
```

When it has been reviewed, merge it. A request can be named by its
number or its exact title:

``` r

git.mr_merge("Count cars by gears", squash = TRUE, delete_branch = TRUE)
git.switch("main")
git.pull()                        # bring the merged work into your copy
```

`squash = TRUE` folds the branch’s commits into one tidy commit on
`main`. `delete_branch = TRUE` removes the branch from the server.
Delete your local copy too:

``` r

git.branch_delete("tidy-analysis")
```

If you decide the work is not wanted,
`git.mr_close("Count cars by gears")` closes the request without merging
it.

## 7. When things go sideways

These are the situations that come up, and what to do about each.

### A teammate pushed first

You commit; meanwhile someone else pushed to the same branch. Your copy
and the server have *diverged*: each has commits the other lacks. At the
console,
[`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
shows both sides, asks how to combine them, does it, and pushes. You can
choose in advance:

``` r

git.push(if_behind = "merge")     # keep both histories, add one merge commit
git.pull(rebase = TRUE)           # or: replay my commits on top of theirs
```

A **merge** is always safe. A **rebase** gives a straighter history but
gives your commits new ids, so only use it on commits nobody else has.
When unsure, merge. If you regret it,
[`git.undo()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
takes it back.

### A conflict

Two people changed the same lines. easygit stops, lists the files, and
never picks a side:

``` r

git.conflicts()                   # which files
git.conflict_view()               # optional: every clash side by side in the Viewer
git.resolve()                     # asks, clash by clash: mine, theirs, both, or type it
# (or by hand: edit the files, delete the <<<<<<< and >>>>>>> lines, git.stage() or git.add())
git.continue()                    # finishes the merge or rebase
git.push()
# ... or give up and go back to how it was:
git.abort()
```

### My request says it cannot be merged

Someone else’s change reached `main` first and now overlaps yours, so
the server cannot merge your request on its own. Bring `main` into your
branch, fix the clash, and push; the request updates by itself:

``` r

git.switch("main")
git.pull()
git.switch("tidy-analysis")
git.merge("main")                 # conflicts? resolve them as above
git.push()
```

### Rebasing a branch

A rebase replays your commits on top of the latest `main`, so the
history reads as one straight line:

``` r

git.switch("tidy-analysis")
git.rebase("main")                # asks first: it rewrites your commits
git.push()                        # enough if you had not pushed this branch yet
git.push(force = TRUE)            # needed if you had (asks twice)
```

Because a rebase gives your commits new ids, a branch you had *already
pushed* no longer matches the server’s copy, and only a force push
replaces it. A force push overwrites what is on the server, so easygit
asks twice, and you should only do it on a branch that nobody else uses.
On a shared branch, merge instead.

### Pull refuses because of unsaved edits

Commit them, or set them aside while you pull:

``` r

git.pull(stash = TRUE)
# or by hand:
git.stash("half-finished idea")
git.pull()
git.stash_pop()
```

The stash is a shelf.
[`git.stash()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md)
saves your edits there and returns your files to how they were at the
last commit. Nothing is deleted; the edits wait on the shelf until you
want them. The shelf can hold more than one stash:

- [`git.stash_list()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md)
  shows what is on it, numbered with the newest as `0`.
- [`git.stash_pop()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md)
  takes the newest stash off the shelf and puts its edits back into your
  files. Name an older one with `index`. (“Pop” is Git’s word for take
  it off and use it.)
- [`git.stash_drop()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md)
  throws a stash away without restoring it. Those edits are gone for
  good, so it asks first.
- `git.stash(untracked = TRUE)` shelves brand-new files too.

If you only want your edits to go away and never come back, use
[`git.discard()`](https://andrew-farrey.github.io/easygit/reference/git.discard.md)
instead. It permanently throws away your unsaved edits and puts your
files back the way they were at your last commit. Nothing is kept and
nothing can bring them back, so easygit shows what will be lost and asks
first. A stash is for edits you intend to keep.

### The server will not accept a push to `main`

Many projects protect `main` so that changes arrive by reviewed request
only. Work on a branch and open a request, as in section 6. If a
protected branch blocks something you really must do, that is a setting
on the project’s web page, by design.

### A file is too large

Servers refuse very large files (GitHub stops at 100 MB per file). Take
the commit back with
[`git.undo()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md),
add the file to `.gitignore` with
[`git.ignore()`](https://andrew-farrey.github.io/easygit/reference/git.ignore.md),
and commit again. Large data usually belongs outside Git entirely.

### Sign-in stopped working

Tokens expire. If a command says the server rejected your sign-in, run
`git.auth_check("your.server")` to see which step is missing, then
[`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
to fix it.

### I cannot reach the server

Internal GitLab servers often need the VPN. The message says “could not
reach” and the host’s name when this is the problem.

### I am working from a fork

A fork is your own copy of someone else’s project. Keep it current with
[`git.fork_sync()`](https://andrew-farrey.github.io/easygit/reference/git.fork_sync.md),
and open requests from it as usual.
[`vignette("github-gitlab")`](https://andrew-farrey.github.io/easygit/articles/github-gitlab.md)
covers forks on both servers.

### I did something I do not understand

[`git.status()`](https://andrew-farrey.github.io/easygit/reference/git.status.md)
is always safe, changes nothing, and says what to do next.
[`git.history()`](https://andrew-farrey.github.io/easygit/reference/git.history.md)
shows what has happened, and
[`git.reflog()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
shows everything you have done, including things that look lost.

## The whole loop on one screen

``` r

git.status()                                      # where am I?
git.pull()                                        # start fresh
git.branch_new("my-change")                       # a branch for this piece of work
# ... edit, add, delete files ...
git.commit("What I changed")                      # save a snapshot (repeat as you go)
git.push()                                        # share the branch
git.mr_new("What I changed")                      # ask for review
git.ci.status()                                   # are the checks green?
git.mr_merge("What I changed", delete_branch = TRUE)
git.switch("main")
git.pull()                                        # bring it home
git.branch_delete("my-change")                    # tidy up
```

## What to read next

- [`vignette("collaboration")`](https://andrew-farrey.github.io/easygit/articles/collaboration.md):
  branches, merging, conflicts and teammates in depth.
- [`vignette("undo")`](https://andrew-farrey.github.io/easygit/articles/undo.md):
  taking back a commit, a pull, a merge or something you pushed.
- [`vignette("authentication")`](https://andrew-farrey.github.io/easygit/articles/authentication.md):
  tokens, SSH, `.Renviron` and Posit Workbench.
- [`vignette("github-gitlab")`](https://andrew-farrey.github.io/easygit/articles/github-gitlab.md):
  where the two servers differ.
- [`vignette("gitlab-ci")`](https://andrew-farrey.github.io/easygit/articles/gitlab-ci.md):
  pipelines, merge requests and project maintenance.
- [`vignette("safety")`](https://andrew-farrey.github.io/easygit/articles/safety.md):
  how easygit protects your work.
