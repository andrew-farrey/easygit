# Signing in to GitHub, GitLab and enterprise servers

To push to or pull from a private repository, or to use a hosting
provider’s features, Git needs to know who you are. easygit lets you set
this up and check it without leaving R. The chunks on this page are not
run when the vignette is built, because they would touch your real
credentials.

## The short version

``` r

library(easygit)

git.auth_status()   # what is set up right now?
git.auth()          # sign in to GitHub
```

[`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
starts by checking what is already set up, so if you are signed in it
says so and stops:

    ── Checking your setup for github.com ──────────────────────
    ✔ Git program                 found
    ✔ Your name and email         set
    ✔ Credential storage          manager
    ✔ A token for github.com      Git credential manager
    ✔ github.com accepts it       signed in as octocat
    ✔ Token permissions           has repo, workflow
    ✔ You are all set. Nothing to do.

When something is missing it shows what, and why, and fixes only that:

    ── Checking your setup for gitlab.com ──────────────────────
    ✔ Git program                 found
    ✔ Your name and email         set
    ✔ Credential storage          manager
    ✖ A token for gitlab.com      none found
        → Create one: git.auth("gitlab.com")
    ─ gitlab.com accepts it       no token to test

Each item has a reason:

| Check | Why it matters |
|----|----|
| Git program | Git’s credential system, which stores your token, is part of Git. |
| Your name and email | Every commit is signed with them; the host uses the email to link commits to you. |
| Credential storage | A token needs somewhere to live. Windows and macOS have one; many Linux servers do not. |
| A token | Your sign-in to the server. |
| The server accepts it | Catches expired or revoked tokens before a push fails. |
| Token permissions | `repo` on GitHub or `api` on GitLab. Optional ones (`workflow`, `write_repository`) are mentioned when missing. |

To fix a missing token,
[`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
reuses what you already have before making anything new:

1.  a token in Git’s credential store (this includes sign-ins made
    through RStudio, `usethis` or GitHub Desktop), or in an environment
    variable;
2.  on GitHub, a sign-in the GitHub CLI (`gh`) already has. easygit
    checks that it works and offers to copy it into Git’s credential
    store;
3.  otherwise a new token, made step by step (below).

### If you already have a token

If you made a token earlier, tell
[`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
when it asks *Do you already have a personal access token?* and it skips
the how-to steps: you paste the token into the box, and easygit checks
it as usual. A broad token (a GitHub “classic” token, or a GitLab token
with the `api` scope) works fine. easygit needs `repo` on GitHub or
`api` on GitLab, and tells you afterwards if something is missing. Paste
the token only into that box, never into a chat or a script.

### Making a new token

If you have never made a token, this is the part to follow slowly.
easygit shows four short steps, one at a time, and waits for you between
them (press Enter for the next one, or `q` to stop):

1.  **Open the token page.** easygit first checks it can reach the
    server. If not, it tells you to connect the VPN. It then opens the
    page, or shows the address to copy into your browser (useful on
    Workbench, where a browser cannot open on your computer). Each
    server’s steps name its exact menus: for GitLab, *avatar \> Edit
    profile \> Access tokens*, with a fallback if your version’s layout
    differs.
2.  **Fill in the form.** Name it `easygit`, pick an expiry date, and
    tick the listed scopes, each with a one-line reason. GitHub’s link
    arrives with the boxes ticked.
3.  **Copy the token** with the copy button. The server shows it only
    once, so keep that page open until step 4 is done.
4.  **Paste it into R.** In RStudio a box appears; elsewhere the console
    asks. Nothing may show as you paste.

Then easygit checks the token before moving on. If something is off, it
says what, removes the bad token so it cannot cause confusion later,
lists the usual causes in order of likelihood (an incomplete copy, the
wrong kind of token, an expired token, missing permissions, single
sign-on on GitHub, the VPN), and lets you paste again, up to three
tries. The checks catch common slips directly: a pasted web address
instead of a token, stray spaces or line breaks, and a token too short
to be real.

To see the checklist without changing anything, or to use it in a
script:

``` r

git.auth_check()                    # the server of this project, or GitHub
git.auth_check("git.mycompany.com")
```

It returns a tibble (`check`, `ok`, `required`, `detail`, `fix`), where
`ok` is `NA` for anything that could not be tested, for example
permissions on a fine-grained GitHub token, which does not report them.

## Supported hosts

| Host | Command |
|----|----|
| GitHub | [`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md) |
| GitLab | `git.auth("gitlab.com")` |
| GitHub Enterprise | `git.auth("github.mycompany.com")` |
| Self-hosted GitLab | `git.auth("gitlab.mycompany.com")` |
| Any other Git server | `git.auth("git.mycompany.com")` (stores the token; no web check) |

easygit recognizes GitHub and GitLab by the host name. For other servers
it stores the credential for Git to use but cannot verify it against an
API.

## What gets stored, and where

For HTTPS you use a **personal access token** in place of a password.
easygit hands it to Git’s credential system through the
[gitcreds](https://gitcreds.r-lib.org/) package, which uses whichever
credential helper Git is configured with:

- Windows: Git Credential Manager (Windows Credential Manager)
- macOS: Keychain
- Linux: libsecret, or the cache helper

Because it is the same store every other Git tool uses, signing in once
works for RStudio’s Git pane, `usethis`, `gert` and the command line
alike.

easygit **never** writes your token to a project file, prints it, or
accepts it as a function argument (arguments are saved in `.Rhistory`).

## Reusing credentials you already have

You do not need to start over. easygit finds:

- tokens already in Git Credential Manager or your keychain (for
  instance from
  [`usethis::create_github_token()`](https://usethis.r-lib.org/reference/github-token.html),
  GitHub Desktop or `gh`);
- environment variables, each used only for the server it belongs to:
  `GITHUB_PAT`, `GITHUB_TOKEN` or `GH_TOKEN` for github.com;
  `GITLAB_PAT` or `GITLAB_TOKEN` for gitlab.com; and `GITLAB_PAT_<HOST>`
  for any other GitLab, for example `GITLAB_PAT_GIT_EXAMPLE_EDU` for
  `git.example.edu`. A token for one server is never sent to another.

[`git.auth_status()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
shows where each credential was found:

``` r

git.auth_status()
#> ✔ github.com: signed in as octocat (Git credential manager)
#> ✖ gitlab.com: no credential. Run `git.auth("gitlab.com")`.
#> ℹ An SSH key exists on this computer (used for git@ addresses).

# It is a tibble:
st <- git.auth_status()
st[c("host", "credential", "source", "valid", "user")]
```

Pass `check = FALSE` to skip the web request (for example when offline).

## First-time setup

### On your own computer (Windows or macOS)

Git ships with a credential manager (Git Credential Manager on Windows,
the Keychain on macOS), so setup is just:

``` r

git.identity("Your Name", "you@example.com")   # once per computer
git.auth()                                      # GitHub; or git.auth("git.mycompany.com")
git.auth_status()                               # confirm it worked
```

### On Posit Workbench or another Linux server

If loading easygit says the **gert package would not load**, and the
message names a file such as `libgit2.so.1.7`, the copy of gert in your
library was built for a different system than the one you are on, so it
cannot find libgit2, the system library that does the Git work.
Reinstall gert on this computer with `install.packages("gert")`. If that
fails too, ask your administrator to install libgit2 (and its
development files if R builds packages from source). Nothing in easygit
works until gert loads.

If you cannot get an administrator,
[`git.setup_libgit2()`](https://andrew-farrey.github.io/easygit/reference/git.setup_libgit2.md)
builds the missing library into a folder you own, with no special
rights. It needs `git`, `cmake`, `make`, a C compiler and the OpenSSL
development files, and it says what is missing before it starts:

``` r

git.setup_libgit2()
```

It downloads libgit2 from GitHub, checks that it is exactly the release
easygit expects, compiles it (a few minutes) and installs it in R’s
per-user data folder for easygit, which survives package updates. Use
`dir =` to choose another place, such as `~/opt/libgit2-1.7.2`. It then
adds one line, `EASYGIT_LIBGIT2`, to your `.Renviron`, which makes
easygit load that copy each time it starts. Run it once. If the server
has libssh2, SSH remotes work through gert too; if not, only HTTPS
remotes do.

Linux has no default place to keep a token, and many servers have none
configured.
[`git.auth_status()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
tells you:

``` r

git.auth_status()
#> ...
#> ⚠ No credential storage is configured on this computer, so a token cannot
#>   be saved. git.auth() will set one up.
```

[`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
then offers a choice before asking for your token:

1.  **Remember it in memory for 8 hours.** The safest option. Nothing is
    written to disk, and you sign in again after the time is up or the
    session restarts.
2.  **Save it in a file in your home folder** (`~/.git-credentials`). It
    survives restarts, which suits servers where sessions are ephemeral,
    but the file is **not encrypted**. easygit asks a second time before
    choosing this.
3.  **Neither.** Use an environment variable or SSH instead (below).

Things worth checking with your Workbench administrator, because they
vary by installation:

- whether Workbench’s *managed credentials* offer GitHub or GitLab
  sign-in for your account. easygit does not need to be told: it uses
  whatever credential helper Git is configured with;
- whether your home folder persists between sessions. If it does not, a
  token saved in memory or a file is lost with the session, and an
  administrator-set helper or SSH key is the better route.

Environment variables work on any server, and
[`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
can set one up for you: see the next section.

An environment variable is enough for everything that talks to the
server’s API (`git.ci.*`, `git.mr*`,
[`git.project()`](https://andrew-farrey.github.io/easygit/reference/git.project.md)).
For
[`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md),
[`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
and
[`git.clone()`](https://andrew-farrey.github.io/easygit/reference/git.init.md)
over HTTPS, Git itself needs the token in its credential store, so
[`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
checks for that separately (“Token for push and pull”) and offers to
copy the token across. Or use SSH.

SSH keys avoid tokens entirely and suit servers well:
`git.auth(method = "ssh")` shows your public key and where to paste it.

## Keeping the token in `.Renviron`

Besides Git’s credential store,
[`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
can keep the token in your `~/.Renviron` file. When it asks where to
keep a new token, choose the second option, or say so up front:

``` r

git.auth("git.mycompany.com", keep = "renviron")   # .Renviron only
git.auth("git.mycompany.com", keep = "both")       # .Renviron and Git's credential store
```

You paste the token into the usual hidden box, easygit checks it with
the server, and only then writes one line to the file:

    # easygit: sign-in token for git.mycompany.com, added 2026-11-25. Permanent until you change or delete the line below.
    GITLAB_PAT_GIT_MYCOMPANY_COM=glpat-...

It also sets the variable for the current session, so there is nothing
to restart. Your other lines in the file are never touched.

**Permanent.** The line stays in the file, and loads in every R session
you start, until you overwrite it (run
[`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
again) or delete it. To delete it, run
`git.auth_remove("git.mycompany.com")`, which asks first, or edit the
file yourself with
[`usethis::edit_r_environ()`](https://usethis.r-lib.org/reference/edit.html).

**Plain text.** `.Renviron` is not encrypted. Anyone who can read your
files, or a backup of your home folder, can read the token. easygit
restricts the file’s permissions on Linux and macOS, and its secret-file
guard will not commit it to Git. Prefer the credential store where you
have one, and give each machine its own token so a leak is easy to
contain.

**Which variable.** `GITHUB_PAT` for github.com, `GITLAB_PAT` for
gitlab.com, and `GITLAB_PAT_<HOST>` for any other GitLab (dots and
dashes become underscores). Each server has its own, so tokens never
mix.

**Which file.** R reads `~/.Renviron` unless the folder you start in has
its own `.Renviron`, in which case it reads that one instead. easygit
warns you when a project file would hide the saved token. Where
`R_ENVIRON_USER` is set, that file is used.

**Where this helps.** Posit Workbench and other servers with no
credential store, scripts, and anywhere you want the token in every R
session. What it does not cover by itself is
[`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
and
[`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
over HTTPS, which need the token in Git’s credential store too. If it is
missing,
[`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
offers to copy it there (or choose *both*), or use SSH.

## Scripts, CI and scheduled jobs

Interactive sign-in needs a person. Unattended, set an environment
variable instead (for example in a repository secret):

``` r

Sys.setenv(GITLAB_PAT_GIT_MYCOMPANY_COM = "<token from your secrets store>")
git.auth_status()
```

Put long-lived tokens in `~/.Renviron`, never in a script or a project
file. easygit’s secret-file guard keeps `.Renviron` out of commits.

## SSH instead of tokens

If you prefer SSH keys:

``` r

git.auth("github.com", method = "ssh")
```

easygit looks for a key in `~/.ssh`, shows the **public** half (safe to
share) and opens the page where you paste it. If you have no key it
points you to
[`credentials::ssh_setup_github()`](https://docs.ropensci.org/credentials/reference/ssh_credentials.html)
or RStudio’s *Tools \> Global Options \> Git/SVN \> Create SSH Key*.
Then use SSH addresses (`git@github.com:user/repo.git`) for your
remotes.

## Signing out

``` r

git.auth_remove("github.com")
```

This removes the saved credential from your credential manager (asking
first). It does **not** delete the token on the website; revoke it under
your account settings if it has been exposed. Credentials that come from
an environment variable cannot be removed by easygit; unset the variable
yourself.

## When something goes wrong

easygit translates authentication failures into a next step. A failed
push looks like this:

    ✖ Could not push to the remote.
    x remote: Invalid username or password.
    i This looks like a sign-in problem. Run `git.auth()` to set up or refresh your credentials.
    i Check what easygit can see with `git.auth_status()`.

| Symptom | Likely cause | Fix |
|----|----|----|
| [`git.auth_status()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md) shows **rejected** | Token expired or revoked | `git.auth("host")` and make a new token |
| Push says permission denied / 403 | Token lacks `repo` (GitHub) or `write_repository` (GitLab) | Create a token with those scopes |
| Works on github.com but not at work | SAML single sign-on | Authorize the token for your organization on the token page |
| Credential store errors | No credential helper configured | Install Git Credential Manager, or see <https://git-scm.com/doc/credential-helpers> |
| Prompts keep appearing | An old credential is cached | `git.auth_remove("host")`, then `git.auth("host")` |

## Privacy

[`git.auth_status()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
and
[`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
make at most one small request per host (`GET /user`) to confirm the
token works. No project information is sent.
