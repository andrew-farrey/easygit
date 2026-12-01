# Sign in to GitHub or GitLab

`git.auth()` checks what is set up for a server, tells you what is
missing and why, and fixes only that, without leaving the console. It
works for GitHub, GitLab and enterprise or self-hosted servers.
`git.auth_check()` shows the same checklist without changing anything,
`git.auth_status()` summarizes every server at once, and
`git.auth_remove()` signs you out.

## Usage

``` r
git.auth(
  host = NULL,
  method = c("https", "ssh"),
  check = TRUE,
  keep = c("ask", "git", "renviron", "both")
)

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

- keep:

  Where to keep a new token: `"git"` (Git's credential store),
  `"renviron"` (your `~/.Renviron` file), `"both"`, or `"ask"` (the
  default), which lets easygit pick: Git's store when there is one, both
  places when the token is already in `.Renviron`, and a question only
  when there is no store. See the section on `.Renviron` below.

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

- **The token is where push and pull look for it.**
  [`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md),
  [`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
  and
  [`git.clone()`](https://andrew-farrey.github.io/easygit/reference/git.init.md)
  read Git's credential store, while the API commands (`git.ci.*`,
  `git.mr*`, `git.project*`) also accept an environment variable. A
  token that only exists as an environment variable passes every other
  check and still fails to push, so this one is checked on its own. If
  it is missing, `git.auth()` offers to copy the token across.

If everything passes, `git.auth()` says so and stops. Otherwise it fixes
the missing items in order, then checks again.

## Getting a token

For web (HTTPS) addresses you use a *personal access token*: a long
password-like string you create on the website. easygit tries, in order:

1.  A token that already exists: in Git's credential store (this
    includes sign-ins made through RStudio, GitHub Desktop or
    `usethis`), or in an environment variable, used only for the server
    it belongs to (`GITHUB_PAT` for github.com, `GITLAB_PAT` for
    gitlab.com, `GITLAB_PAT_<HOST>` for another GitLab).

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
so they are shared with your other Git tools. One token is enough:
easygit's API commands (CI, merge requests, projects) read it from the
same store that
[`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
and
[`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
use. They are **never** written to your project, printed to the console,
or saved in your R history. The token prompt is hidden input, and there
is deliberately no way to pass a token as a function argument.

## Keeping the token in `.Renviron`

By default the token goes into Git's credential store, without a
question, whenever the computer has one (Windows and macOS always do).
If your token already lives in `.Renviron`, `git.auth()` refreshes that
line and also fills Git's store, so the two never disagree. Only a
computer with no credential store (many Linux servers) is asked where to
keep it. If you choose `"renviron"` (or `"both"`), easygit saves the
token as a line in your `~/.Renviron` file, which R reads every time it
starts, and sets it for the current session too. This is useful where
there is no credential store, and for scripts.

Things to know:

- The line **stays there permanently**, and loads in every R session,
  until you overwrite it (run `git.auth()` again) or delete it
  (`git.auth_remove()` does this for you). A comment above the line says
  so.

- `.Renviron` is a plain text file. Anyone who can read your files can
  read the token. easygit restricts the file's permissions on Linux and
  macOS, and will not commit `.Renviron` to Git.

- An environment variable covers everything that talks to the server's
  API (`git.ci.*`, `git.mr*`,
  [`git.project()`](https://andrew-farrey.github.io/easygit/reference/git.project.md)).
  For
  [`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
  and
  [`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
  over HTTPS, Git itself needs the token in its own credential store, so
  `git.auth()` treats that as required and offers to copy the token
  there (or choose `"both"`). SSH remotes do not need it.

- The variable is named for the server: `GITHUB_PAT` for github.com,
  `GITLAB_PAT` for gitlab.com, and `GITLAB_PAT_<HOST>` for any other
  GitLab (for example `GITLAB_PAT_GIT_MYCOMPANY_COM`), so tokens for
  different servers never mix.

- If the folder you are working in has its own `.Renviron`, R reads that
  instead of the one in your home folder. easygit warns you.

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
