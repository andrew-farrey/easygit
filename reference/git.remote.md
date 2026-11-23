# Connect a repository to GitHub, GitLab or another host

A *remote* is a copy of your repository on a server. `git.remote()`
lists them and `git.remote_add()` connects a new one.

## Usage

``` r
git.remote(repo = ".")

git.remote_add(url, name = "origin", repo = ".")
```

## Arguments

- repo:

  Path to the repository.

- url:

  Web address of the remote repository, for example
  `"https://github.com/user/repo.git"`.

- name:

  Nickname for the remote. `"origin"` is the convention.

## Value

`git.remote()` returns a tibble of remote `name`s and `url`s.
`git.remote_add()` invisibly returns the remote name.

## See also

Other collaboration:
[`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)

## Examples

``` r
repo <- git.sandbox()
git.remote(repo = repo)
#> # A tibble: 0 × 2
#> # ℹ 2 variables: name <chr>, url <chr>
git.remote_add("https://github.com/example/example.git", repo = repo)
#> ✔ Added remote origin: <https://github.com/example/example.git>
git.remote(repo = repo)
#> # A tibble: 1 × 2
#>   name   url                                   
#>   <chr>  <chr>                                 
#> 1 origin https://github.com/example/example.git
```
