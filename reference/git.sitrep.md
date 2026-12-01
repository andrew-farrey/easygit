# A status report on how this repository is set up

`git.sitrep()` ("situation report") answers the questions that cause
most early trouble: *who does Git think I am? Where does this repository
push to? Is that my project, someone else's, or my fork of someone
else's? Do I have permission to push? Is each branch following the
branch I expect?*

## Usage

``` r
git.sitrep(check = TRUE, repo = ".")
```

## Arguments

- check:

  Ask the server about each remote. Set `FALSE` to work offline (the
  `role` columns will be `NA`).

- repo:

  Path to the repository.

## Value

A tibble with one row per remote: `remote`, `host`, `provider`,
`protocol` (`"https"` or `"ssh"`), `project`, `role`, `can_push`,
`fork_of`. Printing it also shows your identity and branch tracking.

## Details

For every remote it works out, by asking the server (you must be signed
in; see
[`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)),
which of these situations you are in:

- **ours**: you can push to it. Either it is yours or you collaborate on
  it.

- **theirs**: you can read it but not push. To contribute, fork it with
  [`git.project_fork()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md)
  first.

- **fork**: it is a copy of another project (the `fork_of` column). The
  convention is to name your fork `origin` and the original `upstream`;
  [`git.fork_sync()`](https://andrew-farrey.github.io/easygit/reference/git.fork_sync.md)
  keeps them in step.

- **unknown**: not signed in, or the server could not be reached.

It works the same for GitHub and GitLab.

## See also

Other provider:
[`git.browse()`](https://andrew-farrey.github.io/easygit/reference/git.browse.md),
[`git.group_new()`](https://andrew-farrey.github.io/easygit/reference/git.group_new.md),
[`git.project()`](https://andrew-farrey.github.io/easygit/reference/git.project.md),
[`git.project_new()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md),
[`git.remote_use()`](https://andrew-farrey.github.io/easygit/reference/git.remote_use.md),
[`git.ssh_key_new()`](https://andrew-farrey.github.io/easygit/reference/git.ssh_key_new.md)

## Examples

``` r
repo <- git.sandbox(remote = TRUE)
git.sitrep(check = FALSE, repo = repo)
#> You
#>   Git thinks you are Easy Git <easygit@example.com>
#> 
#> This repository
#>   On branch main, following origin/main
#> 
#> Remotes
#>   origin    NA on NA (other, NA): role unknown (sign in with git.auth() to find out)
```
