# Work on separate lines of development: branches

A *branch* is a parallel copy of your work where you can experiment
without disturbing the main line. Branch names cannot contain spaces.

## Usage

``` r
git.branch(remote = FALSE, repo = ".")

git.branch_new(name, from = "HEAD", switch = TRUE, repo = ".")

git.switch(name, repo = ".")

git.branch_delete(name, force = FALSE, confirm = TRUE, repo = ".")
```

## Arguments

- remote:

  Include branches that exist only on the remote.

- repo:

  Path to the repository.

- name:

  Branch name.

- from:

  Where to start the new branch. Defaults to where you are now.

- switch:

  Switch to the new branch after creating it.

- force:

  Delete a branch even if it has work that was never merged.

- confirm:

  Set to `FALSE` to skip confirmation questions (scripts).

## Value

`git.branch()` returns a tibble with `name`, `current`, `local`,
`upstream`, `updated` and `commit`. The other functions invisibly return
the branch name.

## Details

- `git.branch()` lists branches (the one you are on is marked).

- `git.branch_new()` creates a branch and (by default) switches to it.

- `git.switch()` moves to another branch. Branches that only exist on
  the remote are downloaded and linked automatically.

- `git.branch_delete()` removes a local branch. Branches with unmerged
  work need `force = TRUE` *and* a double confirmation.

Uncommitted changes travel with you when you switch. If they would be
overwritten, easygit stops and tells you to commit or stash first.

## See also

Other branching:
[`git.branch_delete_remote()`](https://andrew-farrey.github.io/easygit/reference/git.branch_delete_remote.md),
[`git.cherry()`](https://andrew-farrey.github.io/easygit/reference/git.cherry.md),
[`git.continue()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md),
[`git.merge()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md),
[`git.resolve()`](https://andrew-farrey.github.io/easygit/reference/git.resolve.md)

## Examples

``` r
repo <- git.sandbox()
git.branch_new("try-something", repo = repo)
#> ✔ Created and switched to try-something.
git.branch(repo = repo)
#> * try-something (local only)
#>   main                     (local only)
git.switch("main", repo = repo)
#> ✔ Switched to main.
```
