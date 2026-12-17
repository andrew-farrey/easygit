# What has changed? Show the state of your repository

`git.status()` is the command to run when you are unsure what is going
on. It tells you which branch you are on, whether you have commits that
are not pushed yet, and which files are changed, staged or new.

## Usage

``` r
git.status(repo = ".")
```

## Arguments

- repo:

  Path to the repository (or any folder inside it). Defaults to the
  current working directory.

## Value

A tibble with columns `file`, `status` (`"new"`, `"modified"`,
`"deleted"`, ...) and `staged` (is it queued for the next commit?).
Branch, upstream and ahead/behind counts are stored as attributes and
shown when printed.

## Details

The result is a
[tibble](https://tibble.tidyverse.org/reference/tibble.html) with one
row per file, so you can filter it like any other data frame. Printing
it gives a friendly summary.

## See also

Other information:
[`git.diff()`](https://andrew-farrey.github.io/easygit/reference/git.diff.md),
[`git.glossary()`](https://andrew-farrey.github.io/easygit/reference/git.glossary.md),
[`git.help()`](https://andrew-farrey.github.io/easygit/reference/git.help.md),
[`git.history()`](https://andrew-farrey.github.io/easygit/reference/git.history.md)

## Examples

``` r
repo <- git.sandbox()
writeLines("new analysis", file.path(repo, "analysis.R"))
git.status(repo = repo)
#> Repository: /tmp/RtmpYsFzgm/easygit-sandbox-195f54c48b89
#> Branch: main
#> ℹ Local only: this branch has not been pushed. Run `git.push()` to publish it.
#> 
#> New files (not tracked yet):
#>   new       analysis.R
#> 
#> Next: `git.commit("describe what you did")`

# It is a tibble, so ordinary data-frame tools work:
st <- git.status(repo = repo)
st$file
#> [1] "analysis.R"
```
