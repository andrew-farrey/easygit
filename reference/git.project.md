# Show details about the project on GitHub or GitLab

Show details about the project on GitHub or GitLab

## Usage

``` r
git.project(repo = ".", remote = NULL)
```

## Arguments

- repo:

  Path to the repository.

- remote:

  Remote name or address. Defaults to the branch's remote.

## Value

A one-row tibble: `provider`, `host`, `project`, `default_branch`,
`visibility`, `url`, plus the provider's full record in `raw`.

## See also

Other provider:
[`git.browse()`](https://andrew-farrey.github.io/easygit/reference/git.browse.md),
[`git.remote_use()`](https://andrew-farrey.github.io/easygit/reference/git.remote_use.md)

## Examples

``` r
if (FALSE) { # \dontrun{
git.project()
} # }
```
