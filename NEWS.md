# easygit 0.1.0.9000

First development release.

* Core workflow: `git.status()`, `git.diff()`, `git.history()`, `git.add()`,
  `git.unstage()`, `git.commit()`, `git.commit_push()`, `git.discard()`.
* Collaboration: `git.push()`, `git.pull()`, `git.fetch()`, `git.remote()`,
  `git.remote_add()`, `git.clone()`, `git.init()`, `git.identity()`.
* Branching: `git.branch()`, `git.branch_new()`, `git.switch()`,
  `git.branch_delete()`, `git.merge()`, `git.merge_abort()`, `git.conflicts()`,
  `git.rebase()`; stashing with `git.stash()`, `git.stash_list()`,
  `git.stash_pop()`, `git.stash_drop()`.
* Authentication for GitHub, GitLab and enterprise hosts over HTTPS and SSH:
  `git.auth()`, `git.auth_status()`, `git.auth_remove()`.
* Safety rails: confirmation (and double confirmation) for destructive
  actions, secret-file protection when staging, no silent merges or conflict
  resolution.
* `git.help()` prints the whole vocabulary; `git.sandbox()` builds a practice
  repository; a load message keeps `.Rprofile` use visible.
