# Throw away uncommitted changes (carefully)

`git.discard()` puts files back the way they were at the last commit.
**The edits you discard cannot be recovered**, so easygit shows what
will be lost and asks first. Discarding *everything* asks twice.

## Usage

``` r
git.discard(files = NULL, confirm = TRUE, repo = ".")
```

## Arguments

- files:

  Files to restore. `NULL` restores every changed file.

- confirm:

  Set to `FALSE` to skip the questions (for scripts).

- repo:

  Path to the repository.

## Value

Invisibly, the files that were restored.

## Details

New files that Git is not tracking are never deleted by this function.

## See also

Other saving work:
[`git.amend()`](https://andrew-farrey.github.io/easygit/reference/git.amend.md),
[`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md),
[`git.release()`](https://andrew-farrey.github.io/easygit/reference/git.release.md),
[`git.stash()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md),
[`git.tag()`](https://andrew-farrey.github.io/easygit/reference/git.tag.md)

## Examples

``` r
repo <- git.sandbox()
writeLines("oops", file.path(repo, "README.md"))
git.discard("README.md", confirm = FALSE, repo = repo)
#> ✔ Restored 1 file to the last commit.
```
