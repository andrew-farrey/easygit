# Choose which remote easygit talks to

When a project has remotes on more than one server (for example `origin`
on your company's GitLab and `github` on GitHub), easygit asks once
which one to use for pipelines and merge requests and remembers it for
the session. `git.remote_use()` sets or changes that choice directly.
You can always override it for a single call with the `remote` argument.

## Usage

``` r
git.remote_use(name = NULL, repo = ".")
```

## Arguments

- name:

  Remote name, as shown by
  [`git.remote()`](https://andrew-farrey.github.io/easygit/reference/git.remote.md).
  Leave `NULL` to pick from a list.

- repo:

  Path to the repository.

## Value

The chosen remote name, invisibly.

## Details

With a single remote there is nothing to choose: easygit reads the
provider from that remote's address.

## See also

Other provider:
[`git.browse()`](https://andrew-farrey.github.io/easygit/reference/git.browse.md),
[`git.group_new()`](https://andrew-farrey.github.io/easygit/reference/git.group_new.md),
[`git.project()`](https://andrew-farrey.github.io/easygit/reference/git.project.md),
[`git.project_new()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md),
[`git.sitrep()`](https://andrew-farrey.github.io/easygit/reference/git.sitrep.md),
[`git.ssh_key_new()`](https://andrew-farrey.github.io/easygit/reference/git.ssh_key_new.md)

## Examples

``` r
repo <- git.sandbox()
git.remote_add("https://gitlab.example.com/team/project.git", repo = repo)
#> ✔ Added remote origin: <https://gitlab.example.com/team/project.git>
git.remote_add("https://github.com/user/project.git", name = "github", repo = repo)
#> ✔ Added remote github: <https://github.com/user/project.git>
git.remote_use("origin", repo = repo)
#> ✔ easygit will use origin (gitlab) for this session.
```
