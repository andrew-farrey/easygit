# Coming from Happy Git with R: what easygit covers

[Happy Git and GitHub for the useR](https://happygitwithr.com/) is the
standard guide for R users learning Git. It teaches the commands and the
setup steps; easygit’s aim is to let you do the same things *from the R
console*, with R objects coming back, on **both GitHub and GitLab**.

This page goes through the book’s parts and says, for each task, which
easygit command does it, or why easygit cannot. Anything marked
**limitation** is a known gap, not an oversight.

How to read the status: **Yes** means a command does it. **Partly**
means it helps but a step stays outside R. **No** means it is out of
scope or not possible, with the reason.

## Installation and setup

| Task in the book | easygit | Status |
|----|----|----|
| Register a GitHub account | Not possible. Sign-up needs a web form, email verification and bot checks, which easygit will never automate. | **No** |
| Install or update R and RStudio | Out of scope. | **No** |
| Install Git | [`git.auth_check()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md) notices when Git is missing and links the installer for your system. It cannot install software for you. | Partly |
| Introduce yourself to Git | `git.identity("Name", "email")` | Yes |
| Set the default branch name | `git.default_branch("main")` | Yes |
| Choose an editor for Git | Not needed: easygit never opens an editor. | No (not needed) |
| Install a Git client | Not needed; [`git.status()`](https://andrew-farrey.github.io/easygit/reference/git.status.md), [`git.diff()`](https://andrew-farrey.github.io/easygit/reference/git.diff.md) and [`git.history()`](https://andrew-farrey.github.io/easygit/reference/git.history.md) replace one for everyday use. | No (not needed) |

## Connect Git, GitHub and RStudio

| Task | easygit | Status |
|----|----|----|
| Make a personal access token | [`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md) opens the right page with the right permissions ticked and walks you through it. Servers do not let a program create a token on your behalf. | Partly |
| Store the token so Git finds it | [`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md) stores it in the operating system’s credential store (or `.Renviron` on request), after checking it works | Yes |
| Check what is set up | [`git.auth_check()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md), [`git.auth_status()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md), [`git.sitrep()`](https://andrew-farrey.github.io/easygit/reference/git.sitrep.md) | Yes |
| Switch a remote between HTTPS and SSH | `git.remote_protocol("origin", "ssh")` | Yes |
| Create SSH keys | [`git.ssh_key_new()`](https://andrew-farrey.github.io/easygit/reference/git.ssh_key_new.md) (an Ed25519 key, never replacing one you have); `git.auth(method = "ssh")` offers it | Yes |
| Register the key with the server | [`git.ssh_key_add()`](https://andrew-farrey.github.io/easygit/reference/git.ssh_key_new.md), or as part of [`git.ssh_key_new()`](https://andrew-farrey.github.io/easygit/reference/git.ssh_key_new.md) (checks whether the server already has it) | Yes |
| Test the SSH sign-in | `git.ssh_test("github.com")` | Yes |
| Clone a repository and push a change | [`git.clone()`](https://andrew-farrey.github.io/easygit/reference/git.init.md) (also `git.clone("owner/name", host = ...)`), [`git.commit_push()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md) | Yes |
| Point RStudio at Git, fix the Git pane | Specific to RStudio’s own settings. | No |
| Fix a missing PATH or Xcode license | Operating-system setup. [`git.auth_check()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md) reports that Git is missing but cannot repair it. | No |
| “Push is grayed out” / no upstream | [`git.upstream()`](https://andrew-farrey.github.io/easygit/reference/git.remote_rename.md) shows what each branch follows; `git.upstream(to = "origin/main")` sets it. [`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md) sets it for you on first push. | Yes |
| Spaces in names, cloud-synced folders, nested repositories | [`git.init()`](https://andrew-farrey.github.io/easygit/reference/git.init.md) and [`git.clone()`](https://andrew-farrey.github.io/easygit/reference/git.init.md) warn about synced folders and nesting | Yes |

## Early GitHub wins

| Task | easygit | Status |
|----|----|----|
| New project, GitHub first | `git.project_new("name", readme = TRUE, connect = FALSE)`, then [`git.clone()`](https://andrew-farrey.github.io/easygit/reference/git.init.md) | Yes |
| Existing project, GitHub first | the same, then copy your files in and [`git.commit_push()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md) | Yes |
| Existing project, GitHub last | [`git.init()`](https://andrew-farrey.github.io/easygit/reference/git.init.md), [`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md), then `git.project_new(push = TRUE)` creates the project, connects it and pushes | Yes |
| Make the folder an RStudio Project | Out of scope (use [`usethis::create_project()`](https://usethis.r-lib.org/reference/create_package.html)) | No |
| Edit a README on the website and pull it | [`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md) | Yes |
| Render an R Markdown document or script | Out of scope: that is rmarkdown’s job. easygit commits the results. | No |
| Make a repository browsable | [`git.browse()`](https://andrew-farrey.github.io/easygit/reference/git.browse.md); commit the rendered `.md` files like any other | Yes |

## Git fundamentals

| Task | easygit | Status |
|----|----|----|
| Commit, status, log, diff | [`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md), [`git.status()`](https://andrew-farrey.github.io/easygit/reference/git.status.md), [`git.history()`](https://andrew-farrey.github.io/easygit/reference/git.history.md), [`git.diff()`](https://andrew-farrey.github.io/easygit/reference/git.diff.md) | Yes |
| Diff between two points in history | `git.diff(from = "v1.0", to = "v2.0")` | Yes |
| Tags | [`git.tag()`](https://andrew-farrey.github.io/easygit/reference/git.tag.md), [`git.tag_new()`](https://andrew-farrey.github.io/easygit/reference/git.tag.md), [`git.tag_delete()`](https://andrew-farrey.github.io/easygit/reference/git.tag.md) | Yes |
| Releases (a page for a tag, with notes) | [`git.release()`](https://andrew-farrey.github.io/easygit/reference/git.release.md), [`git.release_new()`](https://andrew-farrey.github.io/easygit/reference/git.release.md), [`git.release_show()`](https://andrew-farrey.github.io/easygit/reference/git.release.md), [`git.release_delete()`](https://andrew-farrey.github.io/easygit/reference/git.release.md) | Yes (files cannot be attached from R) |
| Clone, fetch, pull, push | [`git.clone()`](https://andrew-farrey.github.io/easygit/reference/git.init.md), [`git.fetch()`](https://andrew-farrey.github.io/easygit/reference/git.push.md), [`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md), [`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md) | Yes |
| Branches: create, switch, merge, abort | [`git.branch_new()`](https://andrew-farrey.github.io/easygit/reference/git.branch.md), [`git.switch()`](https://andrew-farrey.github.io/easygit/reference/git.branch.md), [`git.merge()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md), [`git.abort()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md) | Yes |
| Rename a branch | [`git.branch_rename()`](https://andrew-farrey.github.io/easygit/reference/git.remote_rename.md) here; `git.branch_rename(server = TRUE)` on the server too | Yes |
| Delete a branch on the server | [`git.branch_delete_remote()`](https://andrew-farrey.github.io/easygit/reference/git.branch_delete_remote.md) | Yes |
| Change the project’s default branch | `git.project_default_branch("main")` | Yes |
| Stage and unstage files | [`git.stage()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md) or [`git.add()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md), [`git.unstage()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md) | Yes (whole files; staging part of a file is not supported) |
| Park unfinished work | [`git.stash()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md) (`untracked = TRUE` for new files), [`git.stash_list()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md), [`git.stash_pop()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md), [`git.stash_drop()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md), or `git.pull(stash = TRUE)` | Yes |
| Get an old version of a file | `git.restore("file", from = "HEAD~2")` | Yes |
| Resolve conflicts | [`git.conflicts()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md), [`git.resolve()`](https://andrew-farrey.github.io/easygit/reference/git.resolve.md) (pick mine, theirs or both per clash; [`git.conflict_view()`](https://andrew-farrey.github.io/easygit/reference/git.resolve.md) shows them side by side), [`git.continue()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md) | Yes |
| Remotes: list, add, rename, repoint, remove | [`git.remote()`](https://andrew-farrey.github.io/easygit/reference/git.remote.md), [`git.remote_add()`](https://andrew-farrey.github.io/easygit/reference/git.remote.md), [`git.remote_rename()`](https://andrew-farrey.github.io/easygit/reference/git.remote_rename.md), [`git.remote_set_url()`](https://andrew-farrey.github.io/easygit/reference/git.remote_rename.md), [`git.remote_remove()`](https://andrew-farrey.github.io/easygit/reference/git.remote_rename.md) | Yes |
| Refs such as `HEAD~1` | Accepted wherever a commit is expected: [`git.reset()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md), [`git.restore()`](https://andrew-farrey.github.io/easygit/reference/git.amend.md), [`git.diff()`](https://andrew-farrey.github.io/easygit/reference/git.diff.md), [`git.history()`](https://andrew-farrey.github.io/easygit/reference/git.history.md) | Yes |
| Inspect a ref with `rev-parse` | Not needed: [`git.history()`](https://andrew-farrey.github.io/easygit/reference/git.history.md) shows commit ids | No (not needed) |

## Remote setups

| Task | easygit | Status |
|----|----|----|
| Tell “ours”, “theirs” and “fork” apart | [`git.sitrep()`](https://andrew-farrey.github.io/easygit/reference/git.sitrep.md) asks the server and reports `role`, `can_push` and `fork_of` for every remote, on both GitHub and GitLab | Yes |
| Fork and clone | [`git.project_fork()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md), then [`git.clone()`](https://andrew-farrey.github.io/easygit/reference/git.init.md) | Yes |
| Add the `upstream` remote | [`git.fork_sync()`](https://andrew-farrey.github.io/easygit/reference/git.fork_sync.md) finds the original from the server and adds it | Yes |
| Repair an equivocal setup | [`git.sitrep()`](https://andrew-farrey.github.io/easygit/reference/git.sitrep.md) says what is ambiguous; sign in with [`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md) so it can be checked | Yes |

## Daily workflows

| Pattern in the book | easygit | Status |
|----|----|----|
| The repeated amend | [`git.amend()`](https://andrew-farrey.github.io/easygit/reference/git.amend.md) (refuses once the commit is pushed) | Yes |
| Back out of a work-in-progress commit | [`git.undo()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md), `git.reset(mode = "hard")` | Yes |
| Push was rejected | [`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md) shows both sides and offers merge or rebase, then pushes | Yes |
| Pull when you have local work | `git.pull(stash = TRUE)`, `git.pull(rebase = TRUE)`, `git.pull(merge = TRUE)` | Yes |
| Force push (when you have no collaborators) | `git.push(force = TRUE)` with a double confirmation | Yes |
| See the past | `git.history(file = )`, `git.diff(from = )`, [`git.restore()`](https://andrew-farrey.github.io/easygit/reference/git.amend.md), `git.browse("commits")` | Yes |
| *Blame* (who wrote this line) and permalinks to lines | **Limitation.** Use the website: `git.browse("repo")`. | No |
| Search code, commits and issues across GitHub | **Limitation.** Not provided; [`git.issue()`](https://andrew-farrey.github.io/easygit/reference/git.issue.md) lists a project’s issues. | No |
| Fork, then catch up with the original | [`git.fork_sync()`](https://andrew-farrey.github.io/easygit/reference/git.fork_sync.md) replaces the website’s *Sync fork* button | Yes |
| Explore a pull request locally | [`git.mr_checkout()`](https://andrew-farrey.github.io/easygit/reference/git.fork_sync.md) ([`git.pr_checkout()`](https://andrew-farrey.github.io/easygit/reference/git.fork_sync.md)) downloads it as a branch | Yes |
| Push changes back into someone else’s pull request | **Limitation.** easygit fetches a request for review but does not set up pushing into the contributor’s fork. | No |
| Cherry-pick, “disposable fork”, time-travel to detached HEAD | Not provided. The book itself lists several of these as unwritten. | No |
| `.gitattributes`, “Edit this page” links, ZIP download | Repository settings and web features; out of scope. | No |

## Beyond the book

easygit also covers what the book leaves to the website: CI status,
jobs, logs and errors (`git.ci.*()`), merge and pull requests
([`git.mr()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)),
issues
([`git.issue()`](https://andrew-farrey.github.io/easygit/reference/git.issue.md)),
creating and deleting projects (`git.project_*()`), and taking things
back
([`git.undo()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md),
[`git.revert()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md),
[`git.reset()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)).

## Known limitations, in one place

These are things easygit does not do, and why.

1.  **Accounts and tokens cannot be created from R.** Sign-up is a web
    form, and an ordinary token cannot mint a new one.
    [`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
    takes you to the right page and checks the result.
2.  **SSH keys have no passphrase unless you ask for one, and need
    `ssh-keygen`.** A passphrase typed at the hidden prompt is briefly
    visible to other users of a shared computer while the key is made,
    so on shared servers prefer HTTPS. Only one default key is created;
    extra keys are made in a terminal.
3.  **Protected branches stay protected.** The server refuses to delete
    a protected or default branch; easygit reports that and points to
    the project’s settings, which it cannot change.
4.  **Blame, line permalinks and cross-project search** live on the
    website.
5.  **Pushing into someone else’s pull request** is not supported.
6.  **Software installation and operating-system fixes** (installing
    Git, PATH, Xcode license) are outside what R can do. The one
    exception is libgit2 on a Linux server:
    [`git.setup_libgit2()`](https://andrew-farrey.github.io/easygit/reference/git.setup_libgit2.md)
    builds it into your own folder (see
    [`vignette("workbench")`](https://andrew-farrey.github.io/easygit/articles/workbench.md)).
7.  **R Markdown rendering and RStudio Project creation** belong to
    rmarkdown and usethis.
8.  **Server features are mostly tested against recorded responses.**
    The GitHub and GitLab commands for projects, merge requests, issues,
    releases and CI are tested with simulated replies. The GitLab
    commands have also been run by hand against a self-hosted server.
    Committing and pushing to GitHub is in everyday use, but the GitHub
    API commands have not yet been checked against a live server. Please
    report any difference you meet on your own server.
9.  **Files cannot be attached to a release.**
    [`git.release_new()`](https://andrew-farrey.github.io/easygit/reference/git.release.md)
    creates the release and
    [`git.release_show()`](https://andrew-farrey.github.io/easygit/reference/git.release.md)
    lists its files, but uploading files to it is not supported yet.
