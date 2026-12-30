# Getting Started with easygit

Version control is a safety net for your work. It records snapshots of
your project, lets you see what changed and when, and lets several
people work on the same files without overwriting each other. easygit
lets you do all of that without leaving the R console.

You need to learn a handful of ideas and about ten commands.

## The Ideas

| Word | Plain meaning |
|----|----|
| **Repository** | A project folder that Git is tracking. |
| **Commit** | A saved snapshot, with a message saying what changed. It lives **on your computer**. |
| **Remote** | A copy of the repository on a server such as GitHub or GitLab. |
| **Push** | Upload your commits to the remote. |
| **Pull** | Download other people’s new commits. |
| **Branch** | A parallel line of work, for trying something without disturbing the main one. |

The most important idea is that **committing and pushing are separate
steps**. A commit protects your work on this computer. A push shares it.
easygit always tells you which one just happened.

## See the Whole Vocabulary

``` r

git.help()
#> Look around
#>   git.status()                                                                                                                    What changed? Branch, unpushed commits, files
#>   git.glossary("word")                                                                                                            What does this Git word mean? Plain-language definitions
#>   git.diff()                                                                                                                      Line-by-line changes (what = all/staged/unstaged)
#>   git.history()                                                                                                                   Recent commits; flags ones not pushed yet
#>   git.parents()                                                                                                                   Compare a commit with each numbered parent
#>   git.help()                                                                                                                      Print this list (git.help("branch") filters it)
#> 
#> Save your work
#>   git.commit("message")                                                                                                           Save a snapshot on your computer
#>   git.commit_push("message")                                                                                                      Save and share in one step
#>   git.stage() / git.add() / git.unstage()                                                                                         Choose exactly which files to commit (git.add() is git.stage() by Git's name)
#>   git.discard()                                                                                                                   Throw away uncommitted edits (asks first)
#>   git.stash() / git.stash_pop()                                                                                                   Shelve your edits (kept, not deleted); pop puts them back
#>   git.stash_list() / git.stash_drop()                                                                                             See what is on the shelf; drop throws a stash away for good
#>   git.amend()                                                                                                                     Fold new edits into your last unpushed commit
#>   git.restore("file", from = "HEAD~2")                                                                                            Bring back a file as it was in an earlier commit
#>   git.tag() / git.tag_new("v1.0") / git.tag_delete()                                                                              Name a moment in history (release, submission)
#>   git.release() / git.release_show("v1.0") / git.release_new("v1.0") / git.release_delete()                                       List, read, publish or delete a release page for a tag (GitHub and GitLab; asks first)
#>   git.ignore("pattern")                                                                                                           Add to .gitignore (global = TRUE for all projects)
#> 
#> Undo
#>   git.undo()                                                                                                                      Take back the last commit, pull, merge or rebase (asks first)
#>   git.revert()                                                                                                                    Cancel out an already-pushed commit with a new one
#>   git.reset("HEAD~1")                                                                                                             Move the branch back to an earlier commit (hard mode asks twice)
#>   git.reflog()                                                                                                                    Where your branch has been recently; find lost work
#> 
#> Share
#>   git.push()                                                                                                                      Upload your commits
#>   git.pull()                                                                                                                      Download and bring in new commits (merge = / rebase = when you diverged)
#>   git.fetch()                                                                                                                     Check for new commits without changing files
#>   git.remote() / git.remote_add()                                                                                                 See or connect GitHub/GitLab addresses
#>   git.remote_rename() / git.remote_set_url() / git.remote_remove()                                                                Tidy your remotes
#>   git.remote_protocol("origin", "ssh")                                                                                            Switch a remote between HTTPS and SSH
#>   git.upstream()                                                                                                                  Which remote branch does each branch follow? (set with to =)
#>   git.fork_sync()                                                                                                                 Bring the original project's new commits into your fork
#> 
#> Branches
#>   git.branch()                                                                                                                    List branches
#>   git.branch_new("name")                                                                                                          Start a branch
#>   git.switch("name")                                                                                                              Move to another branch
#>   git.cherry("main")                                                                                                              Compare this branch's patches with main
#>   git.cherry_pick("id")                                                                                                           Copy commits or ranges onto this branch
#>   git.cherry_skip()                                                                                                               Skip a paused commit and continue on this branch
#>   git.merge("name")                                                                                                               Bring a branch into this one (ff = for fast-forward control)
#>   git.update()                                                                                                                    Catch this branch up with the server's main branch
#>   git.rebase()                                                                                                                    Replay your commits on top of another branch
#>   git.conflicts()                                                                                                                 List files with unresolved merge conflicts
#>   git.resolve()                                                                                                                   Settle a merge conflict: pick mine, theirs, both or type it at each clash
#>   git.conflict_view()                                                                                                             See each merge conflict side by side in the Viewer pane
#>   git.continue() / git.abort()                                                                                                    Finish, or back out of, a merge or rebase that hit conflicts
#>   git.merge_abort()                                                                                                               Back out of a conflicted merge (git.abort() does the same)
#>   git.branch_delete("name")                                                                                                       Remove a branch (asks first)
#>   git.branch_rename()                                                                                                             Rename a branch (server = TRUE renames it on GitHub/GitLab too)
#>   git.branch_delete_remote("name")                                                                                                Delete a branch from the server (asks first)
#> 
#> CI/CD (GitLab CI, GitHub Actions)
#>   git.ci.status()                                                                                                                 How is my branch's latest pipeline doing?
#>   git.ci.errors()                                                                                                                 Why did it fail? Error lines from failed jobs
#>   git.ci.history()                                                                                                                Recent pipelines / workflow runs
#>   git.ci.jobs()                                                                                                                   Jobs of one pipeline
#>   git.ci.logs()                                                                                                                   Read a job's log
#>   git.ci.tests()                                                                                                                  Which tests failed
#>   git.ci.artifacts()                                                                                                              List or download build artifacts
#>   git.ci.run() / git.ci.retry()                                                                                                   Start or retry a pipeline (asks first)
#>   git.ci.cancel()                                                                                                                 Stop a running pipeline (asks first)
#> 
#> Merge / pull requests
#>   git.mr()                                                                                                                        List merge requests (GitLab) / pull requests (GitHub)
#>   git.mr_new("title")                                                                                                             Open one from your current branch (asks first)
#>   git.mr_show(id)                                                                                                                 Read one request: its description and the whole discussion
#>   git.mr_comment(id, "text")                                                                                                      Add a comment to a request (asks first)
#>   git.mr_ready(id) / git.mr_draft(id)                                                                                             Mark a draft ready for review, or put a request back into draft (asks first)
#>   git.mr_merge(id) / git.mr_close(id)                                                                                             Merge or close one, by number or exact title (asks first)
#>   git.pr() / git.pr_new() / git.pr_show() / git.pr_comment() / git.pr_ready() / git.pr_draft() / git.pr_merge() / git.pr_close()  Same commands, GitHub names
#>   git.mr_checkout(id) / git.pr_checkout(id)                                                                                       Download a request's code as a local branch to review
#> 
#> Project on the server
#>   git.project()                                                                                                                   Default branch, visibility, URL
#>   git.browse()                                                                                                                    Open the project, pipelines or MRs in your browser
#>   git.remote_use() / git.provider()                                                                                               Choose a remote; declare a server GitLab or GitHub
#>   git.project_new("name")                                                                                                         Create a project on GitLab/GitHub and connect it (asks first)
#>   git.project_list()                                                                                                              Projects you can reach (search = , group = )
#>   git.project_fork()                                                                                                              Copy a project into your own space (asks first)
#>   git.group_new("name", parent = ) / git.group_list() / git.group_delete()                                                        Create, list or delete GitLab groups and subgroups (asks first); on GitHub, list organizations
#>   git.project_delete()                                                                                                            Permanently delete a project (asks twice, type its name)
#>   git.repo_new() / git.repo_list() / git.repo_fork() / git.repo_delete()                                                          Same commands, GitHub names
#>   git.sitrep()                                                                                                                    Who am I, where do I push, is it mine/theirs/a fork? (tibble)
#>   git.project_default_branch("main")                                                                                              Show or change the project's default branch
#> 
#> Issues
#>   git.issue()                                                                                                                     List issues, with comment counts (GitLab and GitHub)
#>   git.issue_show(id)                                                                                                              Read one issue: its description and every comment
#>   git.issue_new("title")                                                                                                          Open an issue (asks first)
#>   git.issue_comment(id, "text") / git.issue_close(id) / git.issue_reopen(id)                                                      Comment on, close or reopen an issue (asks first)
#>   git.issue_edit(id, title = , labels = , assignee = )                                                                            Change an issue's title, description, labels or assignee (asks first)
#> 
#> Sign in
#>   git.ssh_key_new() / git.ssh_key_add() / git.ssh_test()                                                                          Create, register and test an SSH key
#>   git.auth()                                                                                                                      Guided sign-in to GitHub / GitLab / enterprise
#>   git.auth_check()                                                                                                                Checklist of what is set up (changes nothing)
#>   git.auth_status()                                                                                                               Check what is connected
#>   git.auth_remove()                                                                                                               Sign out
#> 
#> Set up
#>   git.default_branch("main")                                                                                                      Name the first branch of every new repository
#>   git.identity("Name", "email")                                                                                                   Tell Git who you are (once)
#>   git.init() / git.clone("url")                                                                                                   Start or download a repository
#>   git.template() / git.template_new("base", "name")                                                                               List your institution's templates; start a project from one
#>   git.setup_libgit2()                                                                                                             On a Linux server where gert will not load, build the library it needs in your own folder
#>   git.sandbox()                                                                                                                   A throwaway practice repository
#> 
#> Details for any command: `?git.commit`. Guides: `vignette("easygit")`. Not sure what a word means? `git.glossary("stash")`
```

Meet a word you do not know, such as stash, upstream or HEAD?
[`git.glossary()`](https://andrew-farrey.github.io/easygit/reference/git.glossary.md)
explains it in plain language, and `git.glossary("stash")` looks up one
word.

``` r

git.glossary("stash")
#> stash
#>   A shelf for unfinished work. Stashing saves your uncommitted edits there
#>   and puts your files back to the last commit. The edits are kept, not
#>   deleted, until you ask for them back. Handy before a pull.
#>   Try: `git.stash()`
#> 
#> pop (stash pop)
#>   Take the newest stash off the shelf and put its edits back into your
#>   files. Once restored, that stash is gone from the shelf.
#>   Try: `git.stash_pop()`
#> 
#> drop (stash drop)
#>   Throw a stash away without restoring it. The shelved edits are lost for
#>   good, so easygit asks first.
#>   Try: `git.stash_drop()`
#> 
#> discard
#>   Throw away your uncommitted edits and put files back the way they were at
#>   the last commit. Unlike a stash, nothing is kept, and it cannot be
#>   undone.
#>   Try: `git.discard()`
```

## Your First Session

This guide runs in a practice repository. In your own project you would
just run these commands in the R console (or the RStudio console) with
your project open.

### One-Time Setup

Tell Git who you are. Do this once per computer; commits are signed with
it.

``` r

git.identity("Ada Lovelace", "ada@example.com")
```

To start tracking an existing folder use
[`git.init()`](https://andrew-farrey.github.io/easygit/reference/git.init.md);
to download a project use
`git.clone("https://github.com/user/project.git")`. To sign in to GitHub
or GitLab see
[`vignette("authentication")`](https://andrew-farrey.github.io/easygit/articles/authentication.md).

### What Changed?

[`git.status()`](https://andrew-farrey.github.io/easygit/reference/git.status.md)
is the command to run whenever you are unsure.

``` r

git.status()
#> Repository: /tmp/RtmpEsmv36/easygit-sandbox-1ffb2ea415ca
#> Branch: main
#> ✔ Up to date with origin/main.
#> 
#> ✔ Nothing to commit. Your working folder is clean.
```

Let’s do some work.

``` r

writeLines(c("library(dplyr)", "mtcars |> count(cyl)"), "analysis.R")
writeLines(c("# Practice project", "", "Now with an analysis."), "README.md")
git.status()
#> Repository: /tmp/RtmpEsmv36/easygit-sandbox-1ffb2ea415ca
#> Branch: main
#> ✔ Up to date with origin/main.
#> 
#> Changed, not staged:
#>   modified  README.md
#> 
#> New files (not tracked yet):
#>   new       analysis.R
#> 
#> Next: `git.commit("describe what you did")`
```

New files are listed separately from changes to files Git already knows.

### Look at the Changes

``` r

git.diff()
#> 1 file changed: +1 -1
#> 
#> diff --git a/README.md b/README.md
#> index 10f4544..90fbdf8 100644
#> --- a/README.md
#> +++ b/README.md
#> @@ -1,3 +1,3 @@
#>  # Practice project
#>  
#> -A sandbox created by easygit.
#> +Now with an analysis.
```

[`git.diff()`](https://andrew-farrey.github.io/easygit/reference/git.diff.md)
returns a tibble, so you can summarize it:

``` r

d <- git.diff()
d[c("file", "additions", "deletions")]
#> 1 file changed: +1 -1
#> 
#> diff --git a/README.md b/README.md
#> index 10f4544..90fbdf8 100644
#> --- a/README.md
#> +++ b/README.md
#> @@ -1,3 +1,3 @@
#>  # Practice project
#>  
#> -A sandbox created by easygit.
#> +Now with an analysis.
```

### Save a Snapshot

``` r

git.commit("Add analysis script")
#> ✔ Committed cc85e74 on your computer: Add analysis script (2 files)
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.
```

Notice what easygit said: the commit is **saved locally only**. Nothing
has been sent to GitHub yet. Check where things stand:

``` r

git.status()
#> Repository: /tmp/RtmpEsmv36/easygit-sandbox-1ffb2ea415ca
#> Branch: main
#> ↑ 1 local commit not pushed to origin/main yet. Run `git.push()`.
#> 
#> ✔ Nothing to commit. Your working folder is clean.
```

### Share It

``` r

git.push()
#> ℹ Pushing 1 commit to origin/main:
#> • cc85e74 Add analysis script
#> ✔ Pushed to origin/main. Your commits are now shared.
```

Or do both in one step next time with `git.commit_push("message")`.

### Review the History

``` r

git.history()
#> cc85e74  just now      Easy Git          Add analysis script
#> 0d5d0c5  just now      Easy Git          Start the practice project
```

[`git.history()`](https://andrew-farrey.github.io/easygit/reference/git.history.md)
returns a tibble: one row per commit, with the author, time and message.
Commits that exist only on your computer are marked `[local only]`.

### Getting Other People’s Work

``` r

git.pull()
#> ✔ Already up to date.
```

[`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
only brings in new commits when that is simple and safe. If you and a
collaborator have both made new commits, it stops and explains your
options instead of guessing. See
[`vignette("collaboration")`](https://andrew-farrey.github.io/easygit/articles/collaboration.md).

## Everyday Commands at a Glance

    #> # A tibble: 12 × 2
    #>    `I want to...`                Run                                            
    #>    <chr>                         <chr>                                          
    #>  1 see what changed              "git.status()  /  git.diff()"                  
    #>  2 save my work                  "git.commit(\"message\")"                      
    #>  3 pick which files to save      "git.stage(\"file.R\")  or  git.add(\"file.R\"…
    #>  4 save and share                "git.commit_push(\"message\")"                 
    #>  5 get my team's work            "git.pull()"                                   
    #>  6 see recent commits            "git.history()"                                
    #>  7 undo uncommitted edits        "git.discard(\"file.R\")   (asks first)"       
    #>  8 take back my last commit/pull "git.undo()"                                   
    #>  9 set unfinished work aside     "git.stash()  /  git.stash_pop()"              
    #> 10 get an old file version back  "git.restore(\"file.R\", from = \"HEAD~2\")"   
    #> 11 try an idea separately        "git.branch_new(\"idea\")"                     
    #> 12 come back to main             "git.switch(\"main\")"

## A Few Safeguards

easygit never commits files that look like secrets, such as `.Renviron`,
`.env`, `.Rhistory`, `.RData` and private keys.

``` r

writeLines("API_KEY=do-not-share", ".Renviron")
writeLines("x <- 2", "more.R")
git.commit("Add more")
#> Warning: Skipped 1 file that looks like secrets: .Renviron
#> ℹ To commit one anyway, name it in `files` and set `allow_risky = TRUE`.
#> ✔ Committed c956893 on your computer: Add more (1 file)
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.
```

The script was committed. The secret stayed behind, and easygit said so.
[`vignette("safety")`](https://andrew-farrey.github.io/easygit/articles/safety.md)
covers the rest.

It also asks before throwing anything away. Discarded edits cannot be
recovered, so easygit shows you what is at stake first:

``` r

git.discard("analysis.R")
#> ! This will permanently throw away your uncommitted edits to the files below.
#> • analysis.R
#> Continue? [y/N]
```

When something fails, for example because you are not signed in or the
remote has new work, the message says what happened and which command to
run next.

## What to Read Next

- [`vignette("workflow")`](https://andrew-farrey.github.io/easygit/articles/workflow.md):
  one piece of work from start to finish on GitHub or GitLab, with the
  awkward moments.
- [`vignette("collaboration")`](https://andrew-farrey.github.io/easygit/articles/collaboration.md):
  branches, merging, conflicts and working with a team.
- [`vignette("undo")`](https://andrew-farrey.github.io/easygit/articles/undo.md):
  taking back a commit, a pull, a merge or something you pushed.
- [`vignette("authentication")`](https://andrew-farrey.github.io/easygit/articles/authentication.md):
  signing in to GitHub, GitLab and company servers.
- [`vignette("workbench")`](https://andrew-farrey.github.io/easygit/articles/workbench.md):
  Posit Workbench and other Linux servers, including what to do if
  easygit says the gert package would not load.
- [`vignette("templates")`](https://andrew-farrey.github.io/easygit/articles/templates.md):
  starting a new project from your institution’s template.
- [`vignette("safety")`](https://andrew-farrey.github.io/easygit/articles/safety.md):
  exactly how easygit protects your work.
- [`?git.commit`](https://andrew-farrey.github.io/easygit/reference/git.commit.md),
  [`?git.push`](https://andrew-farrey.github.io/easygit/reference/git.push.md):
  every command is documented with examples.
