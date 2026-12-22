# Branches on the server

Local branches are your own; the *server's* copies are shared. These
commands change the server's.

## Usage

``` r
git.branch_delete_remote(name, remote = NULL, confirm = TRUE, repo = ".")

git.project_default_branch(
  branch = NULL,
  confirm = TRUE,
  repo = ".",
  remote = NULL
)
```

## Arguments

- name:

  Branch to delete on the server.

- remote:

  Name of the remote (usually `"origin"`). `NULL` uses the branch's own
  remote.

- confirm:

  Set to `FALSE` to skip the confirmation question (scripts).

- repo:

  Path to the repository.

- branch:

  Branch to make the default. `NULL` just shows the current one.

## Value

`git.branch_delete_remote()` invisibly returns `TRUE` when the branch
was removed. `git.project_default_branch()` returns the (new) default
branch's name.

## Details

- `git.branch_delete_remote()` deletes a branch from GitHub or GitLab,
  for example after its merge request is merged. Your local copy is
  untouched. easygit first checks whether the branch has commits that
  are not in the default branch. If it does, the question lists them,
  and if no local branch of yours holds them either, it asks twice,
  because they would be gone for good. Git refuses the deletion if the
  branch tip changes after this check.

- `git.project_default_branch()` shows the project's default branch (the
  one new clones check out and new requests target), or changes it.

- `git.branch_rename(server = TRUE)` (see
  [`git.remote_rename()`](https://andrew-farrey.github.io/easygit/reference/git.remote_rename.md))
  renames a branch on both sides, including moving the default branch.

The server refuses to delete a *protected* branch, or the default
branch; easygit reports what it said and where to change the setting.

## See also

Other branching:
[`git.branch()`](https://andrew-farrey.github.io/easygit/reference/git.branch.md),
[`git.cherry()`](https://andrew-farrey.github.io/easygit/reference/git.cherry.md),
[`git.continue()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md),
[`git.merge()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md),
[`git.resolve()`](https://andrew-farrey.github.io/easygit/reference/git.resolve.md)

## Examples

``` r
if (FALSE) { # \dontrun{
git.branch_delete_remote("feature-trend-figure")
git.project_default_branch("main")
} # }
```
