# Create a throwaway practice repository

`git.sandbox()` builds a small repository in a temporary folder so you
can try commands (or run the examples in this documentation) without
touching real work. With `remote = TRUE` it also creates a local
"remote" so
[`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
and
[`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
can be practiced without a GitHub account.

## Usage

``` r
git.sandbox(remote = FALSE)
```

## Arguments

- remote:

  If `TRUE`, create a bare repository to act as `origin` and push the
  first commit to it.

## Value

The path to the new repository.

## See also

Other setup:
[`git.identity()`](https://andrew-farrey.github.io/easygit/reference/git.identity.md),
[`git.ignore()`](https://andrew-farrey.github.io/easygit/reference/git.ignore.md),
[`git.init()`](https://andrew-farrey.github.io/easygit/reference/git.init.md),
[`git.template()`](https://andrew-farrey.github.io/easygit/reference/git.template.md)

## Examples

``` r
repo <- git.sandbox()
git.status(repo = repo)
#> Repository: /tmp/RtmpS82xZ5/easygit-sandbox-1c781c0a785a
#> Branch: main
#> ℹ Local only: this branch has not been pushed. Run `git.push()` to publish it.
#> 
#> ✔ Nothing to commit. Your working folder is clean.
```
