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

A one-row tibble: `provider`, `host`, `project`, `role` (`"ours"`,
`"theirs"` or `"fork"`), `can_push`, `fork_of`, `default_branch`,
`visibility`, `url`, plus the provider's full record in `raw`.

## See also

Other provider:
[`git.browse()`](https://andrew-farrey.github.io/easygit/reference/git.browse.md),
[`git.group_new()`](https://andrew-farrey.github.io/easygit/reference/git.group_new.md),
[`git.project_new()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md),
[`git.remote_use()`](https://andrew-farrey.github.io/easygit/reference/git.remote_use.md),
[`git.sitrep()`](https://andrew-farrey.github.io/easygit/reference/git.sitrep.md),
[`git.ssh_key_new()`](https://andrew-farrey.github.io/easygit/reference/git.ssh_key_new.md)

## Examples

``` r
if (FALSE) { # \dontrun{
git.project()
} # }
```
