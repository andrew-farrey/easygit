# Manage remotes, tracking and branch names

Everyday tidying of how your repository is connected to GitHub or
GitLab.

## Usage

``` r
git.remote_rename(old, new, repo = ".")

git.remote_set_url(name, url, repo = ".")

git.remote_protocol(name = "origin", protocol = c("https", "ssh"), repo = ".")

git.remote_remove(name, confirm = TRUE, repo = ".")

git.upstream(branch = NULL, to = NULL, repo = ".")

git.branch_rename(new, old = NULL, server = FALSE, confirm = TRUE, repo = ".")

git.default_branch(name = NULL)
```

## Arguments

- repo:

  Path to the repository.

- name, old, new:

  Names of remotes or branches.

- url:

  A repository address.

- protocol:

  `"https"` or `"ssh"`.

- confirm:

  Set to `FALSE` to skip the confirmation question (scripts).

- branch:

  The local branch to look at or set. `NULL` means every branch (when
  looking) or the current one (when setting).

- to:

  The upstream, written `"remote/branch"` such as `"origin/main"`.
  `NULL` just looks.

- server:

  For `git.branch_rename()`: rename on the server as well.

## Value

`git.upstream()` returns a tibble with `branch`, `upstream`, `ahead` and
`behind`. `git.default_branch()` returns the name. The others invisibly
return the remote or branch name.

## Details

- `git.remote_rename()` renames a remote. The convention in a fork is
  `"origin"` for your copy and `"upstream"` for the project you forked.

- `git.remote_set_url()` points a remote at a different address.

- `git.remote_protocol()` switches a remote between **HTTPS** (signs in
  with a token, works everywhere) and **SSH** (signs in with a key),
  keeping the same project.

- `git.remote_remove()` forgets a remote. The server's copy is
  untouched.

- `git.upstream()` shows which remote branch each local branch follows,
  or sets it. A branch with no upstream is why
  [`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
  says it does not know what to pull.

- `git.branch_rename()` renames a local branch, for example `master` to
  `main`.

- `git.default_branch()` shows or sets the name Git gives the first
  branch of every *new* repository on this computer (the modern default
  is `"main"`).
  [`git.init()`](https://andrew-farrey.github.io/easygit/reference/git.init.md)
  follows it too, and starts on `"main"` when none is saved.

## Renaming on the server

`git.branch_rename()` renames on your computer only, unless you give
`server = TRUE`: then it also publishes the new name, moves the
project's default branch if the old name was the default, and deletes
the old name from the server. It stops before changing anything if the
server has commits on that branch that yours does not. People who cloned
the project must update their copies. See also
[`git.branch_delete_remote()`](https://andrew-farrey.github.io/easygit/reference/git.branch_delete_remote.md).

## See also

Other collaboration:
[`git.fork_sync()`](https://andrew-farrey.github.io/easygit/reference/git.fork_sync.md),
[`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md),
[`git.remote()`](https://andrew-farrey.github.io/easygit/reference/git.remote.md)

## Examples

``` r
repo <- git.sandbox()
git.remote_add("https://github.com/example/example.git", repo = repo)
#> ✔ Added remote origin: <https://github.com/example/example.git>
git.remote_rename("origin", "upstream", repo = repo)
#> ✔ Renamed remote origin to upstream.
git.remote_protocol("upstream", "ssh", repo = repo) # only if you use SSH keys
#> ✔ Remote upstream now uses SSH: <git@github.com:example/example.git>
#> ℹ SSH needs a key registered with the server: `git.auth("github.com", method = "ssh")`.
git.remote(repo = repo)
#> # A tibble: 1 × 2
#>   name     url                               
#>   <chr>    <chr>                             
#> 1 upstream git@github.com:example/example.git
```
