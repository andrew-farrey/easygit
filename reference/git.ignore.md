# Keep files out of Git with .gitignore

A `.gitignore` file lists files Git should never track: temporary files,
large data, and anything private. `git.ignore()` adds patterns to it
without you editing the file by hand, skipping any that are already
there.

## Usage

``` r
git.ignore(
  patterns = NULL,
  preset = c("none", "r"),
  global = FALSE,
  repo = "."
)
```

## Arguments

- patterns:

  Character vector of patterns, for example `"data/raw/"`, `"*.log"` or
  `"secrets.csv"`.

- preset:

  `"none"` (the default) or `"r"`: add the usual R patterns too.

- global:

  Use your personal, all-projects ignore file instead of the project's.

- repo:

  Path to the repository (ignored when `global = TRUE`).

## Value

The patterns that were added, invisibly.

## Details

- With `global = FALSE` (the default) the patterns go in the project's
  own `.gitignore`, which is shared with everyone who clones the
  project.

- With `global = TRUE` they go in a personal ignore file that applies to
  *every* repository on your computer and is never shared. This is the
  right place for clutter your tools make, such as `.DS_Store` and
  `.Rhistory`.

- `preset = "r"` adds the usual R and RStudio clutter (`.Rhistory`,
  `.RData`, `.Rproj.user/`, `.Renviron`, `.httr-oauth`, `.DS_Store`).

A pattern only affects files Git is not already tracking. A file that
was committed earlier stays tracked; remove it from Git (keeping your
copy) with `git rm --cached <file>` in a terminal, or restore the old
state with
[`git.undo()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md).

## See also

Other setup:
[`git.identity()`](https://andrew-farrey.github.io/easygit/reference/git.identity.md),
[`git.init()`](https://andrew-farrey.github.io/easygit/reference/git.init.md),
[`git.sandbox()`](https://andrew-farrey.github.io/easygit/reference/git.sandbox.md),
[`git.template()`](https://andrew-farrey.github.io/easygit/reference/git.template.md)

## Examples

``` r
repo <- git.sandbox()
git.ignore(c("data/raw/", "*.log"), preset = "r", repo = repo)
#> ✔ Added 11 patterns to .gitignore: ".Rhistory", ".Rapp.history", ".RData", ".Rdata", ".Ruserdata", ".Rproj.user/", ".httr-oauth", ".Renviron", ".DS_Store", "data/raw/", and "*.log"
readLines(file.path(repo, ".gitignore"))
#>  [1] ".Rhistory"     ".Rapp.history" ".RData"        ".Rdata"       
#>  [5] ".Ruserdata"    ".Rproj.user/"  ".httr-oauth"   ".Renviron"    
#>  [9] ".DS_Store"     "data/raw/"     "*.log"        
```
