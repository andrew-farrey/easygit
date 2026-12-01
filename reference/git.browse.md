# Open the project in your web browser

`git.browse()` opens the repository's page on GitHub or GitLab, or a
specific part of it.

## Usage

``` r
git.browse(
  what = c("repo", "pipelines", "mrs", "issues", "commits", "tags", "branch"),
  repo = ".",
  remote = NULL
)
```

## Arguments

- what:

  Which page: `"repo"`, `"pipelines"` (CI), `"mrs"` (merge / pull
  requests), `"issues"`, `"commits"` (the history of the branch you are
  on, with each commit's changes one click away), `"tags"` or `"branch"`
  (the files on the branch you are on).

- repo:

  Path to the repository.

- remote:

  Remote name or address. Defaults to the branch's remote.

## Value

The URL, invisibly.

## See also

Other provider:
[`git.group_new()`](https://andrew-farrey.github.io/easygit/reference/git.group_new.md),
[`git.project()`](https://andrew-farrey.github.io/easygit/reference/git.project.md),
[`git.project_new()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md),
[`git.remote_use()`](https://andrew-farrey.github.io/easygit/reference/git.remote_use.md),
[`git.sitrep()`](https://andrew-farrey.github.io/easygit/reference/git.sitrep.md),
[`git.ssh_key_new()`](https://andrew-farrey.github.io/easygit/reference/git.ssh_key_new.md)

## Examples

``` r
if (FALSE) { # \dontrun{
git.browse()
git.browse("pipelines")
} # }
```
