# Set work aside temporarily: stash

A *stash* is a shelf for unfinished work. `git.stash()` puts your
uncommitted changes on the shelf and gives you a clean folder, which is
handy before pulling or switching branches. `git.stash_pop()` puts the
latest stash back.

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

  Which stash to use. `0` is the most recent one.

- confirm:

  Set to `FALSE` to skip confirmation questions (scripts).

## Value

`git.stash_list()` returns a tibble of stashes. The others return
invisibly (`TRUE` when something happened).

## See also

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
#> ℹ Bring them back with `git.stash_pop()`.
git.stash_list(repo = repo)
#> # A tibble: 1 × 3
#>   index message                 oid                                     
#>   <int> <chr>                   <chr>                                   
#> 1     0 On main: half-done edit bba58716c79aa2861c74605ca53c5057dcc2f465
git.stash_pop(repo = repo)
#> ✔ Brought your stashed changes back.
```
