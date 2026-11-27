# Package index

## Look around

Understand where you are. These return tibbles and print a readable
summary.

- [`git.status()`](https://andrew-farrey.github.io/easygit/reference/git.status.md)
  : What has changed? Show the state of your repository
- [`git.diff()`](https://andrew-farrey.github.io/easygit/reference/git.diff.md)
  : See exactly what changed in your files
- [`git.history()`](https://andrew-farrey.github.io/easygit/reference/git.history.md)
  : Browse the commit history
- [`git.help()`](https://andrew-farrey.github.io/easygit/reference/git.help.md)
  : The easygit vocabulary at a glance

## Save your work

Commit snapshots, choose files, set work aside, undo edits.

- [`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
  [`git.commit_push()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
  [`git.add()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
  [`git.unstage()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
  : Save your work: stage, commit, and (optionally) push
- [`git.discard()`](https://andrew-farrey.github.io/easygit/reference/git.discard.md)
  : Throw away uncommitted changes (carefully)
- [`git.stash()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md)
  [`git.stash_list()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md)
  [`git.stash_pop()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md)
  [`git.stash_drop()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md)
  : Set work aside temporarily: stash

## Share and collaborate

Push, pull and connect to GitHub, GitLab or any Git server.

- [`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
  [`git.fetch()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
  [`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
  : Share and receive work: push, pull and fetch
- [`git.remote()`](https://andrew-farrey.github.io/easygit/reference/git.remote.md)
  [`git.remote_add()`](https://andrew-farrey.github.io/easygit/reference/git.remote.md)
  : Connect a repository to GitHub, GitLab or another host

## Branches

Work on ideas separately, then combine them.

- [`git.branch()`](https://andrew-farrey.github.io/easygit/reference/git.branch.md)
  [`git.branch_new()`](https://andrew-farrey.github.io/easygit/reference/git.branch.md)
  [`git.switch()`](https://andrew-farrey.github.io/easygit/reference/git.branch.md)
  [`git.branch_delete()`](https://andrew-farrey.github.io/easygit/reference/git.branch.md)
  : Work on separate lines of development: branches
- [`git.merge()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md)
  [`git.merge_abort()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md)
  [`git.conflicts()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md)
  [`git.rebase()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md)
  : Combine branches: merge and rebase
- [`git.continue()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md)
  [`git.abort()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md)
  : Finish or abandon a merge or rebase that stopped on conflicts

## Undo

Take back a commit, a pull, a merge or a push.

- [`git.undo()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
  [`git.revert()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
  [`git.reset()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
  [`git.reflog()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
  : Take things back: undo, revert and reset

## Sign in

Guided, secure authentication without leaving R.

- [`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
  [`git.auth_check()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
  [`git.auth_status()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
  [`git.auth_remove()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
  : Sign in to GitHub or GitLab

## CI/CD and merge requests

GitLab CI and GitHub Actions, merge and pull requests, through one
vocabulary. The provider is detected from the project’s remote.

- [`git.ci.history()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md)
  [`git.ci.status()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md)
  [`git.ci.jobs()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md)
  [`git.ci.logs()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md)
  [`git.ci.errors()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md)
  [`git.ci.artifacts()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md)
  : Inspect CI/CD pipelines from R (GitLab CI and GitHub Actions)
- [`git.ci.run()`](https://andrew-farrey.github.io/easygit/reference/git.ci.run.md)
  [`git.ci.retry()`](https://andrew-farrey.github.io/easygit/reference/git.ci.run.md)
  [`git.ci.cancel()`](https://andrew-farrey.github.io/easygit/reference/git.ci.run.md)
  : Start, retry or cancel a pipeline
- [`git.mr()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
  [`git.mr_new()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
  [`git.mr_merge()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
  [`git.mr_close()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
  [`git.pr()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
  [`git.pr_new()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
  [`git.pr_merge()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
  [`git.pr_close()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
  : Merge requests (GitLab) and pull requests (GitHub)

## The server side of a project

- [`git.project()`](https://andrew-farrey.github.io/easygit/reference/git.project.md)
  : Show details about the project on GitHub or GitLab
- [`git.browse()`](https://andrew-farrey.github.io/easygit/reference/git.browse.md)
  : Open the project in your web browser
- [`git.remote_use()`](https://andrew-farrey.github.io/easygit/reference/git.remote_use.md)
  : Choose which remote easygit talks to
- [`git.provider()`](https://andrew-farrey.github.io/easygit/reference/git.provider.md)
  : Tell easygit which kind of server a host is

## Set up and practice

- [`git.init()`](https://andrew-farrey.github.io/easygit/reference/git.init.md)
  [`git.clone()`](https://andrew-farrey.github.io/easygit/reference/git.init.md)
  : Start or download a repository
- [`git.identity()`](https://andrew-farrey.github.io/easygit/reference/git.identity.md)
  : Tell Git who you are
- [`git.sandbox()`](https://andrew-farrey.github.io/easygit/reference/git.sandbox.md)
  : Create a throwaway practice repository
- [`easygit`](https://andrew-farrey.github.io/easygit/reference/easygit-package.md)
  [`easygit-package`](https://andrew-farrey.github.io/easygit/reference/easygit-package.md)
  : easygit: Git, GitHub and GitLab from simple R console commands
