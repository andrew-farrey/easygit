# Package index

## Look Around

Understand where you are. These return tibbles and print a readable
summary.

- [`git.status()`](https://andrew-farrey.github.io/easygit/reference/git.status.md)
  : What has changed? Show the state of your repository
- [`git.diff()`](https://andrew-farrey.github.io/easygit/reference/git.diff.md)
  : See exactly what changed in your files
- [`git.history()`](https://andrew-farrey.github.io/easygit/reference/git.history.md)
  : Browse the commit history
- [`git.parents()`](https://andrew-farrey.github.io/easygit/reference/git.parents.md)
  : Inspect a commit's parents and compare their changes
- [`git.help()`](https://andrew-farrey.github.io/easygit/reference/git.help.md)
  : The easygit vocabulary at a glance
- [`git.glossary()`](https://andrew-farrey.github.io/easygit/reference/git.glossary.md)
  : What the Git words mean

## Save Your Work

Commit snapshots, choose files, set work aside, undo edits.

- [`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
  [`git.commit_push()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
  [`git.stage()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
  [`git.add()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
  [`git.unstage()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
  : Save your work: stage, commit, and (optionally) push
- [`git.amend()`](https://andrew-farrey.github.io/easygit/reference/git.amend.md)
  [`git.restore()`](https://andrew-farrey.github.io/easygit/reference/git.amend.md)
  : Fix up your last commit, or fetch an old version of a file
- [`git.tag()`](https://andrew-farrey.github.io/easygit/reference/git.tag.md)
  [`git.tag_new()`](https://andrew-farrey.github.io/easygit/reference/git.tag.md)
  [`git.tag_delete()`](https://andrew-farrey.github.io/easygit/reference/git.tag.md)
  : Tags: name a moment in your history
- [`git.ignore()`](https://andrew-farrey.github.io/easygit/reference/git.ignore.md)
  : Keep files out of Git with .gitignore
- [`git.discard()`](https://andrew-farrey.github.io/easygit/reference/git.discard.md)
  : Throw away uncommitted changes (carefully)
- [`git.stash()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md)
  [`git.stash_list()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md)
  [`git.stash_pop()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md)
  [`git.stash_drop()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md)
  : Set work aside temporarily: stash

## Share and Collaborate

Push, pull and connect to GitHub, GitLab or any Git server.

- [`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
  [`git.fetch()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
  [`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
  : Share and receive work: push, pull and fetch
- [`git.remote()`](https://andrew-farrey.github.io/easygit/reference/git.remote.md)
  [`git.remote_add()`](https://andrew-farrey.github.io/easygit/reference/git.remote.md)
  : Connect a repository to GitHub, GitLab or another host
- [`git.remote_rename()`](https://andrew-farrey.github.io/easygit/reference/git.remote_rename.md)
  [`git.remote_set_url()`](https://andrew-farrey.github.io/easygit/reference/git.remote_rename.md)
  [`git.remote_protocol()`](https://andrew-farrey.github.io/easygit/reference/git.remote_rename.md)
  [`git.remote_remove()`](https://andrew-farrey.github.io/easygit/reference/git.remote_rename.md)
  [`git.upstream()`](https://andrew-farrey.github.io/easygit/reference/git.remote_rename.md)
  [`git.branch_rename()`](https://andrew-farrey.github.io/easygit/reference/git.remote_rename.md)
  [`git.default_branch()`](https://andrew-farrey.github.io/easygit/reference/git.remote_rename.md)
  : Manage remotes, tracking and branch names
- [`git.fork_sync()`](https://andrew-farrey.github.io/easygit/reference/git.fork_sync.md)
  [`git.mr_checkout()`](https://andrew-farrey.github.io/easygit/reference/git.fork_sync.md)
  [`git.pr_checkout()`](https://andrew-farrey.github.io/easygit/reference/git.fork_sync.md)
  : Keep a fork current, and try out a teammate's request

## Branches

Work on ideas separately, then combine them.

- [`git.branch()`](https://andrew-farrey.github.io/easygit/reference/git.branch.md)
  [`git.branch_new()`](https://andrew-farrey.github.io/easygit/reference/git.branch.md)
  [`git.switch()`](https://andrew-farrey.github.io/easygit/reference/git.branch.md)
  [`git.branch_delete()`](https://andrew-farrey.github.io/easygit/reference/git.branch.md)
  : Work on separate lines of development: branches
- [`git.merge()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md)
  [`git.update()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md)
  [`git.merge_abort()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md)
  [`git.conflicts()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md)
  [`git.rebase()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md)
  : Combine branches: merge and rebase
- [`git.cherry()`](https://andrew-farrey.github.io/easygit/reference/git.cherry.md)
  [`git.cherry_pick()`](https://andrew-farrey.github.io/easygit/reference/git.cherry.md)
  [`git.cherry_skip()`](https://andrew-farrey.github.io/easygit/reference/git.cherry.md)
  : Compare patches and copy commits between branches
- [`git.continue()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md)
  [`git.abort()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md)
  : Finish or abandon a merge, rebase, revert or cherry-pick
- [`git.resolve()`](https://andrew-farrey.github.io/easygit/reference/git.resolve.md)
  [`git.conflict_view()`](https://andrew-farrey.github.io/easygit/reference/git.resolve.md)
  : Settle merge conflicts by choosing a side
- [`git.branch_delete_remote()`](https://andrew-farrey.github.io/easygit/reference/git.branch_delete_remote.md)
  [`git.project_default_branch()`](https://andrew-farrey.github.io/easygit/reference/git.branch_delete_remote.md)
  : Branches on the server

## Undo

Take back a commit, a pull, a merge or a push.

- [`git.undo()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
  [`git.revert()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
  [`git.reset()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
  [`git.reflog()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
  : Take things back: undo, revert and reset

## Sign In

Guided, secure authentication without leaving R.

- [`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
  [`git.auth_check()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
  [`git.auth_status()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
  [`git.auth_remove()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
  : Sign in to GitHub or GitLab

## CI/CD and Merge Requests

GitLab CI and GitHub Actions, merge and pull requests, through one
vocabulary. The provider is detected from the project’s remote.

- [`git.ci.history()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md)
  [`git.ci.status()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md)
  [`git.ci.jobs()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md)
  [`git.ci.logs()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md)
  [`git.ci.errors()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md)
  [`git.ci.tests()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md)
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
  [`git.mr_ready()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
  [`git.mr_draft()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
  [`git.mr_comment()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
  [`git.mr_show()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
  [`git.pr()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
  [`git.pr_new()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
  [`git.pr_merge()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
  [`git.pr_close()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
  [`git.pr_ready()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
  [`git.pr_draft()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
  [`git.pr_comment()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
  [`git.pr_show()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
  : Merge requests (GitLab) and pull requests (GitHub)
- [`git.issue()`](https://andrew-farrey.github.io/easygit/reference/git.issue.md)
  [`git.issue_show()`](https://andrew-farrey.github.io/easygit/reference/git.issue.md)
  [`git.issue_new()`](https://andrew-farrey.github.io/easygit/reference/git.issue.md)
  [`git.issue_comment()`](https://andrew-farrey.github.io/easygit/reference/git.issue.md)
  [`git.issue_close()`](https://andrew-farrey.github.io/easygit/reference/git.issue.md)
  [`git.issue_reopen()`](https://andrew-farrey.github.io/easygit/reference/git.issue.md)
  [`git.issue_edit()`](https://andrew-farrey.github.io/easygit/reference/git.issue.md)
  : Issues on GitHub and GitLab
- [`git.release()`](https://andrew-farrey.github.io/easygit/reference/git.release.md)
  [`git.release_show()`](https://andrew-farrey.github.io/easygit/reference/git.release.md)
  [`git.release_new()`](https://andrew-farrey.github.io/easygit/reference/git.release.md)
  [`git.release_delete()`](https://andrew-farrey.github.io/easygit/reference/git.release.md)
  : Releases on GitHub and GitLab

## The Server Side of a Project

- [`git.project()`](https://andrew-farrey.github.io/easygit/reference/git.project.md)
  : Show details about the project on GitHub or GitLab
- [`git.project_new()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md)
  [`git.project_list()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md)
  [`git.project_fork()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md)
  [`git.project_delete()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md)
  [`git.repo_new()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md)
  [`git.repo_list()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md)
  [`git.repo_fork()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md)
  [`git.repo_delete()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md)
  : Create, find, fork and delete projects on GitHub or GitLab
- [`git.group_new()`](https://andrew-farrey.github.io/easygit/reference/git.group_new.md)
  [`git.group_list()`](https://andrew-farrey.github.io/easygit/reference/git.group_new.md)
  [`git.group_delete()`](https://andrew-farrey.github.io/easygit/reference/git.group_new.md)
  : Create, find and delete groups and subgroups
- [`git.sitrep()`](https://andrew-farrey.github.io/easygit/reference/git.sitrep.md)
  : A status report on how this repository is set up
- [`git.ssh_key_new()`](https://andrew-farrey.github.io/easygit/reference/git.ssh_key_new.md)
  [`git.ssh_key_add()`](https://andrew-farrey.github.io/easygit/reference/git.ssh_key_new.md)
  [`git.ssh_test()`](https://andrew-farrey.github.io/easygit/reference/git.ssh_key_new.md)
  : SSH keys: create one, register it, test it
- [`git.browse()`](https://andrew-farrey.github.io/easygit/reference/git.browse.md)
  : Open the project in your web browser
- [`git.remote_use()`](https://andrew-farrey.github.io/easygit/reference/git.remote_use.md)
  : Choose which remote easygit talks to
- [`git.provider()`](https://andrew-farrey.github.io/easygit/reference/git.provider.md)
  : Tell easygit which kind of server a host is

## Set Up and Practice

- [`git.init()`](https://andrew-farrey.github.io/easygit/reference/git.init.md)
  [`git.clone()`](https://andrew-farrey.github.io/easygit/reference/git.init.md)
  : Start or download a repository
- [`git.template()`](https://andrew-farrey.github.io/easygit/reference/git.template.md)
  [`git.template_new()`](https://andrew-farrey.github.io/easygit/reference/git.template.md)
  : List and start from institutional templates
- [`git.identity()`](https://andrew-farrey.github.io/easygit/reference/git.identity.md)
  : Tell Git who you are
- [`git.setup_libgit2()`](https://andrew-farrey.github.io/easygit/reference/git.setup_libgit2.md)
  : Build libgit2 for the gert package, for servers that lack it
- [`git.sandbox()`](https://andrew-farrey.github.io/easygit/reference/git.sandbox.md)
  : Create a throwaway practice repository
- [`easygit`](https://andrew-farrey.github.io/easygit/reference/easygit-package.md)
  [`easygit-package`](https://andrew-farrey.github.io/easygit/reference/easygit-package.md)
  : easygit: Git, GitHub and GitLab from simple R console commands
