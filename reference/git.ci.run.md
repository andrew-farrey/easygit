# Start, retry or cancel a pipeline

These change things on the server, and a pipeline may deploy or publish,
so each one asks for confirmation first (see `confirm`). In scripts they
refuse to run unless you pass `confirm = FALSE`.

## Usage

``` r
git.ci.run(
  branch = NULL,
  workflow = NULL,
  variables = NULL,
  confirm = TRUE,
  repo = ".",
  remote = NULL
)

git.ci.retry(
  run = NULL,
  confirm = TRUE,
  branch = NULL,
  repo = ".",
  remote = NULL
)

git.ci.cancel(
  run = NULL,
  confirm = TRUE,
  branch = NULL,
  repo = ".",
  remote = NULL
)
```

## Arguments

- branch:

  Branch to look at. `NULL` means the branch you are on.

- workflow:

  GitHub only: workflow file name or id, e.g. `"ci.yml"`.

- variables:

  Optional named list or character vector of variables (GitLab CI
  variables, or GitHub workflow inputs), e.g. `c(ENV = "staging")`.

- confirm:

  Set to `FALSE` to skip the confirmation question (scripts).

- repo:

  Path to the repository.

- remote:

  Remote name, or a project address such as
  `"https://git.mycompany.com/team/project"`, to inspect a project you
  have not cloned.

- run:

  A pipeline / run id (see
  [`git.ci.history()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md)).
  `NULL` means the latest one on `branch`.

## Value

The pipeline/run id, invisibly (GitHub's dispatch returns none, so `NA`
there).

## Details

- `git.ci.run()` starts a new pipeline for a branch. On GitHub you must
  say which `workflow` (its file name, such as `"ci.yml"`) because only
  workflows with a `workflow_dispatch` trigger can be started manually.

- `git.ci.retry()` re-runs the failed jobs of a pipeline / run.

- `git.ci.cancel()` stops a running pipeline / run.

## See also

Other CI/CD:
[`git.ci`](https://andrew-farrey.github.io/easygit/reference/git.ci.md),
[`git.issue()`](https://andrew-farrey.github.io/easygit/reference/git.issue.md),
[`git.mr()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)

## Examples

``` r
if (FALSE) { # \dontrun{
git.ci.run()
git.ci.run("main", variables = c(DEPLOY = "false"))
git.ci.run(workflow = "ci.yml")     # GitHub
git.ci.retry()
git.ci.cancel()
} # }
```
