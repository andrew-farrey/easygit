# Tell easygit which kind of server a host is

easygit recognizes `github.*` and `gitlab.*` host names automatically.
For a server with an unrelated name (for example your university's
`git.myuniversity.edu`) it asks the server the first time it is needed.
That needs the server to be reachable, so an internal server may need
the VPN. If it cannot be reached or does not answer, easygit asks you
which kind it is, and `git.provider()` is the same thing as a command.

## Usage

``` r
git.provider(host, provider = c("gitlab", "github", "forget"), save = TRUE)
```

## Arguments

- host:

  Server name, such as `"git.mycompany.com"`.

- provider:

  `"gitlab"` or `"github"`, or `"forget"` to remove a saved answer.

- save:

  Keep the answer for future R sessions. Defaults to `TRUE`.

## Value

Invisibly, the named vector of known hosts.

## Details

The answer is saved in R's per-user configuration folder
(`tools::R_user_dir("easygit", "config")`), so you only do this once per
computer. Nothing is added to your `.Rprofile`. Use `"forget"` to remove
a host, or `save = FALSE` to last only for the current R session.

## See also

Other authentication:
[`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)

## Examples

``` r
if (FALSE) { # \dontrun{
git.provider("git.mycompany.com", "gitlab")
git.provider("git.mycompany.com", "forget")
} # }
```
