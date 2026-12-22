# Set work aside temporarily: stash

A *stash* is a shelf for unfinished work. `git.stash()` takes the edits
you have made since your last commit, saves them on the shelf, and puts
your files back the way they were at that commit. The edits are **not
deleted**. They stay on the shelf until you ask for them back, which
makes this the safe way to clear your folder before
[`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
or before switching branches. (`git.pull(stash = TRUE)` does the
shelving, pulling and restoring for you.)

## Usage

``` r
git.stash(message = "", untracked = FALSE, repo = ".")

git.stash_list(repo = ".")

git.stash_pop(index = 0, repo = ".")

git.stash_drop(index = 0, confirm = TRUE, repo = ".")
```

## Arguments

- message:

  Optional label to remember what is on the shelf.

- untracked:

  Also stash brand-new files that Git is not tracking yet.

- repo:

  Path to the repository.

- index:

  Which stash to use, as numbered by `git.stash_list()`. `0` is the
  newest one.

- confirm:

  Set to `FALSE` to skip confirmation questions (scripts).

## Value

`git.stash_list()` returns a tibble of stashes. The others return
invisibly (`TRUE` when something happened).

## Details

The four functions work like this:

- `git.stash()` puts your current edits on the shelf.

- `git.stash_list()` shows what is on the shelf. Each stash has a number
  (`index`, with `0` the newest) and the label you gave it.

- `git.stash_pop()` takes a stash off the shelf and puts its edits back
  into your files. ("Pop" is Git's word for take it off the shelf and
  use it.) Once the edits are back, that stash is gone from the shelf.

- `git.stash_drop()` throws a stash away **without** restoring it. Those
  edits are lost for good, so easygit asks first.

If you just want your edits to disappear and have no plan to use them
again, use
[`git.discard()`](https://andrew-farrey.github.io/easygit/reference/git.discard.md)
instead. It **permanently throws away** your unsaved edits and puts your
files back the way they were at your last commit. Nothing is kept and
nothing can bring them back, so easygit shows what will be lost and asks
first. A stash is for edits you want to keep.

## See also

[`git.glossary()`](https://andrew-farrey.github.io/easygit/reference/git.glossary.md)
for the meaning of other Git words.

Other saving work:
[`git.amend()`](https://andrew-farrey.github.io/easygit/reference/git.amend.md),
[`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md),
[`git.discard()`](https://andrew-farrey.github.io/easygit/reference/git.discard.md),
[`git.release()`](https://andrew-farrey.github.io/easygit/reference/git.release.md),
[`git.tag()`](https://andrew-farrey.github.io/easygit/reference/git.tag.md)

## Examples

``` r
repo <- git.sandbox()
writeLines("unfinished", file.path(repo, "README.md"))
git.stash("half-done edit", repo = repo)
#> ✔ Shelved your changes. Your folder now matches the last commit.
#> ℹ Your edits are saved, not deleted. Bring them back with `git.stash_pop()`, or see the shelf with `git.stash_list()`.
git.stash_list(repo = repo)
#> ℹ 1 stash on the shelf. index 0 is the newest. Put one back into your files with `git.stash_pop(index = 0)`, or throw one away for good with `git.stash_drop(index = 0)`.
#> # A tibble: 1 × 3
#>   index message                 oid                                     
#>   <int> <chr>                   <chr>                                   
#> 1     0 On main: half-done edit 1ee77ea90e901385b3bab8a9b8cef4c4c207d6d5
git.stash_pop(repo = repo)
#> ✔ Brought your stashed changes back.
#> ℹ The edits are in your files again, and that stash is no longer on the shelf.
```
