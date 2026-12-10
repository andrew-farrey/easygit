# Tags: name a moment in your history

A *tag* is a permanent, human-friendly name for one commit, such as
`"v1.0.3"` or `"submitted-to-journal"`. Unlike a branch it never moves.
Tags are how you mark releases, submissions and "the version that
produced the paper".

## Usage

``` r
git.tag(repo = ".")

git.tag_new(
  name,
  message = NULL,
  ref = "HEAD",
  push = FALSE,
  remote = NULL,
  repo = "."
)

git.tag_delete(
  name,
  delete_remote = FALSE,
  remote = NULL,
  confirm = TRUE,
  repo = "."
)
```

## Arguments

- repo:

  Path to the repository.

- name:

  The tag's name, for example `"v1.0.0"`. No spaces.

- message:

  A note describing the tag. Defaults to the name.

- ref:

  The commit to tag: an id from
  [`git.history()`](https://andrew-farrey.github.io/easygit/reference/git.history.md),
  a branch name, or `"HEAD"` (the default, your latest commit).

- push:

  Also send the tag to the remote.

- remote:

  Remote to push to, or to delete from. `NULL` uses the branch's own
  remote (usually `"origin"`).

- delete_remote:

  Also delete the tag on the remote.

- confirm:

  Set to `FALSE` to skip the confirmation question (scripts).

## Value

`git.tag()` returns a tibble with `name`, `commit` and `message`.
`git.tag_new()` and `git.tag_delete()` invisibly return the tag name.

## Details

- `git.tag()` lists them, newest first.

- `git.tag_new()` creates one on the current commit (or any commit).

- `git.tag_delete()` removes one.

Tags are only on your computer until you share them:
`git.tag_new(push = TRUE)` does both in one step. GitHub and GitLab both
show tags (and the releases built on them) on the project's page.

## See also

Other saving work:
[`git.amend()`](https://andrew-farrey.github.io/easygit/reference/git.amend.md),
[`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md),
[`git.discard()`](https://andrew-farrey.github.io/easygit/reference/git.discard.md),
[`git.release()`](https://andrew-farrey.github.io/easygit/reference/git.release.md),
[`git.stash()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md)

## Examples

``` r
repo <- git.sandbox()
git.tag_new("v0.1.0", "First draft", repo = repo)
#> ✔ Tagged `041f479` as v0.1.0 on your computer.
#> ℹ It is not on the remote yet. Share it with `git.tag_new(..., push = TRUE)` next time, or `gert::git_tag_push("v0.1.0")`.
git.tag(repo = repo)
#> v0.1.0   91ca7e7 Start the practice project
```
