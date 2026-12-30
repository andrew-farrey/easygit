# GitLab, Merge Requests and CI/CD

easygit works the same way on **GitLab** (gitlab.com or your
organization’s own server) and **GitHub** (github.com or Enterprise).
This guide covers the parts that talk to the server rather than to your
local repository: signing in, pipelines, and merge requests. The chunks
are not run when the vignette is built, because they need a real server.

## It Works Out the Provider for You

You do not tell easygit “this is GitLab”. It reads the address of the
project’s Git remote.

``` r

git.remote()
#>   name   url
#> 1 origin https://git.mycompany.com/analytics/cohort-study.git
```

| Remote address looks like | easygit decides |
|----|----|
| `github.com`, or a host containing `github` | GitHub |
| `gitlab.com`, or a host containing `gitlab` | GitLab |
| anything else, such as `git.mycompany.com` | It asks the server (one small request, remembered) |

Asking the server needs the server to be reachable, and an internal
server often needs the **VPN**. If easygit cannot tell, it asks you:

``` r

git.ci.status()
#> easygit could not tell what kind of server git.mycompany.com is. If it is an
#> internal server, is the VPN connected? Otherwise, which is it?
#>   1: GitLab (including a university or company GitLab)
#>   2: GitHub Enterprise
#>   3: Something else
#> Number (blank to cancel): 1
#> ✔ git.mycompany.com will be treated as gitlab.
#> ℹ Saved in ~/.local/share/.../providers.csv, so you will not need to do this again on this computer.
```

The answer is saved in R’s per-user configuration folder, not in your
`.Rprofile`, so it is a one-time step. You can also say it directly, and
undo it:

``` r

git.provider("git.mycompany.com", "gitlab")
git.provider("git.mycompany.com", "forget")
```

### Both GitHub and GitLab in One Project

Some projects have a remote on each, for example your company’s GitLab
as `origin` and a public mirror on GitHub. easygit asks which to use,
once, and remembers for the session:

``` r

git.ci.status()
#> Which remote should easygit use for this project?
#>   1: github  (github.com / github)
#>   2: origin  (git.mycompany.com / gitlab)
#> Number (blank to cancel): 2
#> ✔ Using origin for this session. Change it with git.remote_use().
```

Choose directly with `git.remote_use("origin")`, or for a single call
with the `remote` argument: `git.ci.status(remote = "github")`. In
scripts nobody can be asked, so easygit uses the branch’s own remote
(normally `origin`) and says so.

## Signing In to Your GitLab

``` r

git.auth()                       # uses this project's server if it has a remote
git.auth("git.mycompany.com")    # or name the server
```

With no host,
[`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
uses the server of the current project’s remote. If the project has
none, it shows a list (GitHub, GitLab, any server you have used) and
lets you pick or type another.

The token page opens with the right permissions pre-selected. For
everything in this guide your GitLab token needs the **`api`** scope. A
read-only token (`read_api`) can list pipelines, jobs, logs and merge
requests but cannot start, retry, cancel or merge anything. On GitHub
use `repo` and `workflow`.

``` r

git.auth_status()
#> ✔ github.com: signed in as octocat (Git credential manager)
#> ✔ git.mycompany.com: signed in as afarrey (Git credential manager)
```

See
[`vignette("authentication")`](https://andrew-farrey.github.io/easygit/articles/authentication.md)
for details, including tokens in environment variables for scheduled
jobs.

## CI/CD: Is My Branch Green?

``` r

git.ci.status()
#> ✖ Pipeline 4812 FAILED on feature/trend (a1b2c3d) 4 min ago
#>   https://git.mycompany.com/analytics/cohort-study/-/pipelines/4812
#>   Jobs: 3 success, 1 failed, 1 skipped
#>   ✖ unit-tests (test)
#>   Why? git.ci.errors()   Full log: git.ci.logs()
```

### Why Did It Fail?

Reading raw CI logs is slow.
[`git.ci.errors()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md)
pulls the error lines out of every failed job (and ignores harmless ones
such as `0 errors`):

``` r

git.ci.errors()
#> ✖ unit-tests (test)
#>      41 -- 1. Failure (test-cohort.R:27:3): ages are filtered --
#>      42 Expected 18 to equal 21.
#>      58 ERROR: Job failed: exit code 1
```

To see which tests failed, rather than which log lines look wrong:

``` r

git.ci.tests()
```

On GitLab this reads the *test report*, the list of each test and
whether it passed, which exists when a job declares JUnit result files
under `artifacts: reports: junit`. GitHub has no such report, so there
you get the *annotations* (problems a job pinned to a line of a file):
failures and warnings only.

Jobs from *child pipelines* (pipelines that one of your jobs started)
are listed with the rest, named `"trigger-job: job"`.

When you need the whole story:

``` r

git.ci.logs()                      # first failed job, last 100 lines
git.ci.logs(job = "unit-tests", tail = NULL)   # a named job, everything
```

Color codes, GitLab section markers and GitHub timestamps are stripped.

### The Rest of the Vocabulary

``` r

git.ci.history(n = 10)                 # recent pipelines on this branch
git.ci.history(status = "failed")      # only the failures
git.ci.jobs()                          # jobs grouped by stage, with durations
git.ci.artifacts()                     # what did the pipeline produce?
git.ci.artifacts(to = "artifacts")     # download it (never overwrites)
```

Everything is a tibble, so ordinary analysis works:

``` r

library(dplyr)
git.ci.history(n = 50) |>
  count(status)

git.ci.jobs() |>
  arrange(desc(duration)) |>
  select(name, stage, duration)
```

The provider’s own fields are kept in the `raw` list-column when you
need something easygit does not surface.

### Starting, Retrying and Canceling

These change things on the server, and a pipeline may deploy, so easygit
asks first. In scripts they refuse unless you pass `confirm = FALSE`.

``` r

git.ci.run()                                   # new pipeline for this branch
git.ci.run("main", variables = c(DEPLOY = "false"))
git.ci.retry()                                 # re-run the failed jobs
git.ci.cancel()                                # stop a running pipeline
```

On GitHub,
[`git.ci.run()`](https://andrew-farrey.github.io/easygit/reference/git.ci.run.md)
needs the workflow (`git.ci.run(workflow = "ci.yml")`) because only
workflows with a `workflow_dispatch` trigger can be started by hand.

### A Project You Have Not Cloned

``` r

git.ci.status(remote = "https://git.mycompany.com/analytics/other-project")
```

## Merge Requests

GitLab calls them merge requests (`!12`); GitHub calls them pull
requests (`#12`). easygit uses one vocabulary, and `git.pr*()` are
aliases for people who think in GitHub terms.

``` r

git.mr()                          # open merge requests
#> !12    opened  Add trend figure  (feature/trend -> main, ada)
#> !11    opened  [draft] Cleanup   (cleanup -> main, grace)

git.push()                        # the branch must be on the server first
git.mr_new("Add trend figure", description = "Closes the plotting task.")
git.mr_new("Early draft", draft = TRUE)

git.mr_ready("Early draft")       # the work is ready for review (asks first)
git.mr_draft("Early draft")       # ...or not after all: back into draft
git.mr_comment(12, "Rebased.")    # add to the discussion (asks first)
git.mr_show(12)                   # read it: description, comments, notes on files

git.mr_merge(12)                  # by number (asks first)
git.mr_merge("Add trend figure")  # or by exact title: one call, no lookup
git.mr_merge(12, squash = TRUE, delete_branch = TRUE)
git.mr_close(11)
```

Every command that acts on one request takes its number or its exact
title in quotes. A title is matched against the open requests, ignoring
case and a leading `Draft:`. If nothing matches, or two requests share
the title, easygit stops and tells you; it never guesses, because a
wrong guess would merge or close the wrong request.

**What a draft is for.** A draft says “not ready for review yet”.
Colleagues can look at it, and CI runs on it, but the server refuses to
merge it. That keeps half-finished work from being merged by accident.
When the work is ready, run
[`git.mr_ready()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md):
on GitLab that removes the `Draft:` prefix from the title, and on GitHub
it uses the “ready for review” action. Then
[`git.mr_merge()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
works. If you try to merge a draft, easygit says so and points you to
[`git.mr_ready()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
instead of showing a bare server error.

[`git.mr_show()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
is how you read what reviewers said: the description first, then each
comment in order, including notes attached to a particular file. It
returns a tibble (`kind`, `author`, `created`, `body`, `file`), so you
can filter it like any other. The server’s own notes (“added 2 commits”)
are hidden unless you pass `system = TRUE`.

Opening, commenting, changing draft state, merging and closing notify
other people and change shared branches, so each asks for confirmation.
After a merge on the server, run
[`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
to bring it into your copy.

A typical loop:

``` r

git.branch_new("feature/trend")
# ... edit ...
git.commit_push("Add trend figure")
git.mr_new("Add trend figure")
git.ci.status()                 # wait for green
git.ci.errors()                 # red? see why, fix, then:
git.commit_push("Fix age filter")
git.ci.status()
git.mr_merge("Add trend figure", squash = TRUE)
git.switch("main")
git.pull()
```

## Other Server Operations

``` r

git.project()        # default branch, visibility, URL
git.browse()         # open the project in your browser
git.browse("pipelines")
git.browse("mrs")
```

## Self-Hosted Notes

- **VPN.** Internal servers often need one. A failed request says so
  (“Could not reach …, check your connection or VPN”).
- **Subgroups.** `team/subgroup/project` works; easygit encodes the path
  correctly.
- **Custom ports.** HTTPS addresses such as
  `https://host:8443/team/project` are honored. SSH ports in `ssh://`
  remotes are not used for the API.
- **Certificates.** Servers with a private certificate authority need
  the CA to be trusted by your system (or set `CURL_CA_BUNDLE`), as for
  any HTTPS tool.
- **Permissions.** A `403` means the token lacks a scope, or your
  organization requires you to authorize it (SSO). A `404` on a private
  project usually means no access, since private projects look missing
  without it.

## Command Summary

| Task | GitLab and GitHub |
|----|----|
| Latest pipeline | [`git.ci.status()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md) |
| Why it failed | [`git.ci.errors()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md) |
| Recent pipelines | [`git.ci.history()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md) |
| Jobs / log | [`git.ci.jobs()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md), [`git.ci.logs()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md) |
| Test results | [`git.ci.tests()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md) |
| Artifacts | [`git.ci.artifacts()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md) |
| Start / retry / cancel | [`git.ci.run()`](https://andrew-farrey.github.io/easygit/reference/git.ci.run.md), [`git.ci.retry()`](https://andrew-farrey.github.io/easygit/reference/git.ci.run.md), [`git.ci.cancel()`](https://andrew-farrey.github.io/easygit/reference/git.ci.run.md) |
| List / open / merge / close | [`git.mr()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md), [`git.mr_new()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md), [`git.mr_merge()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md), [`git.mr_close()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md) |
| Read / comment | [`git.mr_show()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md), [`git.mr_comment()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md) |
| Mark ready / back into draft | [`git.mr_ready()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md), [`git.mr_draft()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md) |
| Project info / browser | [`git.project()`](https://andrew-farrey.github.io/easygit/reference/git.project.md), [`git.browse()`](https://andrew-farrey.github.io/easygit/reference/git.browse.md) |
| Which remote / which kind of server | [`git.remote_use()`](https://andrew-farrey.github.io/easygit/reference/git.remote_use.md), [`git.provider()`](https://andrew-farrey.github.io/easygit/reference/git.provider.md) |
