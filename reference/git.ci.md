# Inspect CI/CD pipelines from R (GitLab CI and GitHub Actions)

One vocabulary for both providers. easygit works out which one you use
from the repository's remote, so the same commands work on gitlab.com, a
self-hosted GitLab, github.com and GitHub Enterprise. Everything returns
tibbles you can analyze; provider-specific detail is preserved in the
`raw` list-column.

## Usage

``` r
git.ci.history(n = 20, branch = NULL, status = NULL, repo = ".", remote = NULL)

git.ci.status(branch = NULL, repo = ".", remote = NULL)

git.ci.jobs(run = NULL, branch = NULL, repo = ".", remote = NULL)

git.ci.logs(
  job = NULL,
  run = NULL,
  tail = 100,
  branch = NULL,
  repo = ".",
  remote = NULL
)

git.ci.errors(
  run = NULL,
  max_lines = 15,
  branch = NULL,
  repo = ".",
  remote = NULL
)

git.ci.tests(run = NULL, branch = NULL, repo = ".", remote = NULL)

git.ci.artifacts(
  run = NULL,
  to = NULL,
  branch = NULL,
  repo = ".",
  remote = NULL
)
```

## Arguments

- n:

  How many to list.

- branch:

  Branch to look at. `NULL` means the branch you are on.

- status:

  Only pipelines with this (normalized) status, for example `"failed"`.

- repo:

  Path to the repository.

- remote:

  Remote name, or a project address such as
  `"https://git.mycompany.com/team/project"`, to inspect a project you
  have not cloned.

- run:

  A pipeline / run id (see `git.ci.history()`). `NULL` means the latest
  one on `branch`.

- job:

  A job id or job name. `NULL` picks the first failed job, or the last
  job if none failed.

- tail:

  Show only the last this-many lines of a log. `NULL` shows all.

- max_lines:

  Maximum error lines to keep per failed job.

- to:

  Folder to download artifacts into. `NULL` just lists them.

## Value

Tibbles, as described for each function. `git.ci.status()` returns a
one-row tibble for the latest run with its jobs in the `jobs` attribute.
A project with no pipelines yet is not an error: the functions say so,
and return an empty result (`git.ci.history()`, `git.ci.errors()`) or
`NULL` invisibly (`git.ci.status()`, `git.ci.jobs()`, `git.ci.logs()`,
`git.ci.artifacts()`).
[`git.ci.retry()`](https://andrew-farrey.github.io/easygit/reference/git.ci.run.md)
and
[`git.ci.cancel()`](https://andrew-farrey.github.io/easygit/reference/git.ci.run.md)
still stop with an error, since they cannot act on nothing.

## Details

- `git.ci.status()` shows the latest pipeline (GitLab) or workflow run
  (GitHub) for your branch, and which jobs failed.

- `git.ci.history()` lists recent pipelines/runs.

- `git.ci.jobs()` lists the jobs of one pipeline/run.

- `git.ci.logs()` reads a job's log.

- `git.ci.errors()` pulls out the error lines from every failed job, so
  you do not have to scroll through logs.

- `git.ci.tests()` lists test results. A *test report* is the list of
  each test and whether it passed, which GitLab builds from the JUnit
  files a job declares under `artifacts: reports: junit`. GitHub has no
  such report, so there it returns the *annotations* (problems a job
  pinned to a line of a file) instead: failures and warnings only, not
  passing tests.

- `git.ci.artifacts()` lists, and optionally downloads, build artifacts.

A GitLab job can start another pipeline, called a *child* or
*downstream* pipeline. Its jobs are included, named
`"trigger-job: job"`. GitHub runs one *workflow run* per workflow file,
so the latest commit can have several: these functions look at all of
them.

You must be signed in: see
[`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md).
The token needs the `api` scope on GitLab, or `repo` and `workflow` on
GitHub.

## Statuses

Provider statuses are normalized to `"success"`, `"failed"`,
`"running"`, `"pending"`, `"canceled"`, `"skipped"`, `"manual"` or
`"other"`. The provider's own value is kept in `raw_status`.

## See also

Other CI/CD:
[`git.ci.run()`](https://andrew-farrey.github.io/easygit/reference/git.ci.run.md),
[`git.issue()`](https://andrew-farrey.github.io/easygit/reference/git.issue.md),
[`git.mr()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)

## Examples

``` r
if (FALSE) { # \dontrun{
git.ci.status()          # how is my branch doing?
git.ci.errors()          # why did it fail?
git.ci.history(n = 10)
git.ci.jobs()
git.ci.logs()            # log of the first failed job
git.ci.artifacts(to = "artifacts")

# A project you have not cloned (e.g. internal GitLab)
git.ci.status(remote = "https://git.mycompany.com/team/project")
} # }
```
