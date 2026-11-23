# Sign in to GitHub or GitLab

`git.auth()` checks what is set up for a server, tells you what is
missing and why, and fixes only that, without leaving the console. It
works for GitHub, GitLab and enterprise or self-hosted servers.
`git.auth_check()` shows the same checklist without changing anything,
`git.auth_status()` summarizes every server at once, and
`git.auth_remove()` signs you out.

## Usage

``` r
git.auth(host = NULL, method = c("https", "ssh"), check = TRUE)

git.auth_check(host = NULL, check = TRUE)

git.auth_status(host = NULL, check = TRUE)

git.auth_remove(host = NULL, confirm = TRUE)
```

## Arguments

- host:

  Server name, such as `"github.com"`, `"gitlab.com"` or
  `"git.mycompany.com"`. Leave it out and easygit uses the server of the
  current project's remote; if the project has none (or you want a
  different server) it shows a list of the servers it knows about,
  including GitHub and GitLab, and lets you choose or type another.

- method:

  `"https"` (token, the default and easiest) or `"ssh"`.

- check:

  If `TRUE`, ask the provider whether the credential works and what it
  is allowed to do. This makes one or two small web requests per host.

- confirm:

  Set to `FALSE` to skip the confirmation question.

## Value

`git.auth_check()` returns the checklist as a tibble with columns `id`,
`check`, `ok` (`TRUE`, `FALSE`, or `NA` when it could not be tested),
`required`, `detail` and `fix`. `git.auth_status()` returns a tibble
with one row per host: `host`, `provider`, `credential` (is a token
available?), `source` (where it was found), `valid` (`TRUE`/`FALSE`/`NA`
if not checked or offline), `user` (the account name the provider
reports) and `ssh_key`. Secrets are never included. `git.auth()` and
`git.auth_remove()` return the host invisibly.

## What it checks

- **Git** is installed.

- **Your name and email** are set (every commit is signed with them).

- **Credential storage** exists, so a token has somewhere to live.

- **A token** is available for the server.

- **The server accepts it** (one small web request to ask who you are).

- **The token's permissions** cover what easygit does: `repo` on GitHub,
  `api` on GitLab. Workflows and pushing over HTTPS are mentioned when
  optional permissions are missing.

If everything passes, `git.auth()` says so and stops. Otherwise it fixes
the missing items in order, then checks again.

## Getting a token

For web (HTTPS) addresses you use a *personal access token*: a long
password-like string you create on the website. easygit tries, in order:

1.  A token that already exists: in Git's credential store (this
    includes sign-ins made through RStudio, GitHub Desktop or
    `usethis`), or in an environment variable (`GITHUB_PAT`,
    `GITHUB_TOKEN`, `GH_TOKEN`, `GITLAB_PAT`, `GITLAB_TOKEN`).

2.  On GitHub, a sign-in the GitHub CLI (`gh`) already has. easygit
    offers to copy it into Git's credential store, after checking that
    it works.

3.  A new token. For github.com, easygit uses
    [`usethis::create_github_token()`](https://usethis.r-lib.org/reference/github-token.html)
    to open the token page with sensible permissions. For GitLab and
    other servers it opens the server's own token page with the
    permissions pre-selected.

Tokens are kept by Git's credential system (Windows Credential Manager,
the macOS Keychain, or whatever helper Git is configured with on Linux),
so they are shared with your other Git tools. They are **never** written
to your project, printed to the console, or saved in your R history. The
token prompt is hidden input, and there is deliberately no way to pass a
token as a function argument.

For SSH, `git.auth(method = "ssh")` finds your public key and tells you
where to paste it.

Non-interactive use (CI, scheduled jobs): set one of the environment
variables above instead of calling `git.auth()`, and use
`git.auth_check()` to confirm it works.

## See also

Other authentication:
[`git.provider()`](https://andrew-farrey.github.io/easygit/reference/git.provider.md)

## Examples

``` r
if (FALSE) { # \dontrun{
git.auth_status()
git.auth_check()                # what is set up? changes nothing
git.auth()                       # check, then fix what is missing
git.auth("gitlab.com")
git.auth("git.mycompany.com")    # self-hosted
git.auth_remove("github.com")
} # }
```
