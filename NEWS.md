# easygit 0.1.0.9000

First development release.

* `git.auth_check()` now says explicitly when it is falling back to
  `github.com` because the project has no single remote, instead of seeming to
  check a server you did not ask for.
* `git.mr(state = "merged")` (and `"closed"`) now pages through the server's
  list until it has found the requested number, instead of filtering one page
  and silently returning fewer results.

* Core workflow: `git.status()`, `git.diff()`, `git.history()`, `git.add()`,
  `git.unstage()`, `git.commit()`, `git.commit_push()`, `git.discard()`.
* Collaboration: `git.push()`, `git.pull()`, `git.fetch()`, `git.remote()`,
  `git.remote_add()`, `git.clone()`, `git.init()`, `git.identity()`.
* Branching: `git.branch()`, `git.branch_new()`, `git.switch()`,
  `git.branch_delete()`, `git.merge()`, `git.merge_abort()`, `git.conflicts()`,
  `git.rebase()`; stashing with `git.stash()`, `git.stash_list()`,
  `git.stash_pop()`, `git.stash_drop()`.
* Authentication for GitHub, GitLab and enterprise hosts over HTTPS and SSH:
  `git.auth()`, `git.auth_check()`, `git.auth_status()`, `git.auth_remove()`.
  `git.auth()` first checks Git, your identity, credential storage, the token,
  whether the server accepts it, and its permissions; stops if all is well;
  otherwise fixes only what is missing. It reuses existing credentials
  (including a GitHub CLI sign-in, with your say-so) and uses
  `usethis::create_github_token()` for github.com. With no `host`, it uses the
  server of the project's remote, or offers a list.
* `git.auth()` can keep the token in `~/.Renviron` instead of, or as well as,
  Git's credential store (`keep = "renviron"` or `"both"`, or choose when asked).
  The token is checked before it is written; the line is permanent until you
  overwrite it or run `git.auth_remove()`; the file is plain text, and easygit
  says so. The variable is named for the server (`GITLAB_PAT_GIT_EXAMPLE_EDU`),
  so tokens for different servers never mix, and a generic `GITLAB_PAT` is no
  longer sent to servers other than gitlab.com (it used to be tried on every
  GitLab, including internal ones with a different token).
* The test suite is non-interactive by default and restores every option it
  sets, so running `devtools::test()` from RStudio no longer asks questions or
  leaves settings behind.
* The token walkthrough is step by step: it checks the server is reachable
  (VPN hint), shows four short steps naming the exact buttons and scopes for
  GitHub, GitLab or other servers, pauses between them, checks the pasted token
  for common slips, explains likely causes if the server rejects it, and lets
  you retry up to three times.
* CI/CD for GitLab CI and GitHub Actions through one vocabulary:
  `git.ci.status()`, `git.ci.history()`, `git.ci.jobs()`, `git.ci.logs()`,
  `git.ci.errors()`, `git.ci.artifacts()`, and confirmed `git.ci.run()`,
  `git.ci.retry()`, `git.ci.cancel()`.
* Merge requests (GitLab) and pull requests (GitHub): `git.mr()`,
  `git.mr_new()`, `git.mr_merge()`, `git.mr_close()`, with `git.pr*()` aliases.
* The provider is detected from the project's remote, including self-hosted
  servers (probed, then remembered). With remotes on several servers easygit
  asks which to use (`git.remote_use()`); `git.provider()` declares a host
  GitLab or GitHub. `git.project()` and `git.browse()` show or open the
  project on the server.
* `git.auth()` detects when Git has no credential store (common on Linux
  servers such as Posit Workbench) and offers to set one up (memory cache, or
  a home-folder file after an explicit second confirmation).
  `git.auth_status()` reports the credential-storage state.
* `git.push()` now defaults to `origin` rather than the alphabetically first
  remote when a new branch has no upstream.
* Safety rails: confirmation (and double confirmation) for destructive
  actions, secret-file protection when staging, no silent merges or conflict
  resolution.
* `git.help()` prints the whole vocabulary; `git.sandbox()` builds a practice
  repository; a load message keeps `.Rprofile` use visible.
