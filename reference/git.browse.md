# Open the project in your web browser

`git.browse()` opens the repository's page on GitHub or GitLab, or a
specific part of it.

## Usage

``` r
git.browse(
  what = c("repo", "pipelines", "mrs", "branch"),
  repo = ".",
  remote = NULL
)
```

## Arguments

- what:

  Which page: `"repo"`, `"pipelines"` (CI), `"mrs"` (merge / pull
  requests) or `"branch"` (the branch you are on).

- repo:

  Path to the repository.

- remote:

  Remote name or address. Defaults to the branch's remote.

## Value

The URL, invisibly.

## See also

Other provider:
[`git.project()`](https://andrew-farrey.github.io/easygit/reference/git.project.md),
[`git.remote_use()`](https://andrew-farrey.github.io/easygit/reference/git.remote_use.md)

## Examples

``` r
if (FALSE) { # \dontrun{
git.browse()
git.browse("pipelines")
} # }
```
