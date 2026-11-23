# See exactly what changed in your files

`git.diff()` shows line-by-line changes. By default it compares your
files with the last commit, so it covers everything you would lose if
you discarded your work.

## Usage

``` r
git.diff(file = NULL, what = c("all", "unstaged", "staged"), repo = ".")
```

## Arguments

- file:

  Optional file(s) to limit the comparison to.

- what:

  Which changes to show: `"all"` (everything since the last commit, the
  default), `"unstaged"` (not yet staged), or `"staged"` (queued for the
  next commit).

- repo:

  Path to the repository.

## Value

A tibble with one row per changed file and columns `file`, `additions`
and `deletions`. The full patch text is attached as the `patch`
attribute and shown (with color) when the result is printed. New files
that Git is not tracking yet do not appear in diffs; use
[`git.status()`](https://andrew-farrey.github.io/easygit/reference/git.status.md)
to see them.

## See also

Other information:
[`git.help()`](https://andrew-farrey.github.io/easygit/reference/git.help.md),
[`git.history()`](https://andrew-farrey.github.io/easygit/reference/git.history.md),
[`git.status()`](https://andrew-farrey.github.io/easygit/reference/git.status.md)

## Examples

``` r
repo <- git.sandbox()
writeLines(c("first line", "second line"), file.path(repo, "README.md"))
git.diff(repo = repo)
#> 1 file changed: +2 -3
#> 
#> diff --git a/README.md b/README.md
#> index 10f4544..06fcdd7 100644
#> --- a/README.md
#> +++ b/README.md
#> @@ -1,3 +1,2 @@
#> -# Practice project
#> -
#> -A sandbox created by easygit.
#> +first line
#> +second line

# The tibble is handy for summaries
d <- git.diff(repo = repo)
sum(d$additions)
#> [1] 2
```
