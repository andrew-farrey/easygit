# Tell Git who you are

Every commit is signed with a name and email. `git.identity()` shows or
sets them. Set them once per computer; GitHub and GitLab use the email
to link commits to your account.

## Usage

``` r
git.identity(name = NULL, email = NULL, global = TRUE, repo = ".")
```

## Arguments

- name:

  Your name, for example `"Ada Lovelace"`. Leave `NULL` to just look.

- email:

  Your email address. Leave `NULL` to just look.

- global:

  If `TRUE` (default), store the identity for every repository on this
  computer. If `FALSE`, store it for `repo` only.

- repo:

  Path to the repository (only used when `global = FALSE` or when
  looking).

## Value

A list with `name` and `email`, invisibly when you set them.

## See also

Other setup:
[`git.ignore()`](https://andrew-farrey.github.io/easygit/reference/git.ignore.md),
[`git.init()`](https://andrew-farrey.github.io/easygit/reference/git.init.md),
[`git.sandbox()`](https://andrew-farrey.github.io/easygit/reference/git.sandbox.md),
[`git.template()`](https://andrew-farrey.github.io/easygit/reference/git.template.md)

## Examples

``` r
repo <- git.sandbox()
git.identity(repo = repo)
#> ℹ Commits are signed as Easy Git <easygit@example.com>.
git.identity("Ada Lovelace", "ada@example.com", global = FALSE, repo = repo)
#> ✔ Commits will be signed as Ada Lovelace <ada@example.com> for this repository only.
```
