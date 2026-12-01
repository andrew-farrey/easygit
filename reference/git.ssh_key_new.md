# SSH keys: create one, register it, test it

An **SSH key** is a pair of files that let Git sign in to GitHub or
GitLab without a token: a *private* key that stays on your computer and
a *public* key you register with the server. These commands do the whole
job from R.

## Usage

``` r
git.ssh_key_new(
  host = NULL,
  title = NULL,
  upload = TRUE,
  passphrase = FALSE,
  confirm = TRUE
)

git.ssh_key_add(host = NULL, key = NULL, title = NULL, confirm = TRUE)

git.ssh_test(host = NULL)
```

## Arguments

- host:

  Server name, for example `"github.com"` or `"git.mycompany.com"`. If
  you are signed in to only one server, that one is used.

- title:

  The name shown next to the key in your account settings. Defaults to
  your computer's name.

- upload:

  Register the new key with your account straight away.

- passphrase:

  Protect the private key with a passphrase (typed at a hidden prompt).
  See the section on the private key.

- confirm:

  Set to `FALSE` to skip the confirmation question (scripts).

- key:

  Path of the *public* key (ending `.pub`) to register. `NULL` uses the
  first one found in `~/.ssh`.

## Value

`git.ssh_key_new()` and `git.ssh_key_add()` invisibly return the path of
the public key. `git.ssh_test()` returns `TRUE` or `FALSE` invisibly.

## Details

- `git.ssh_key_new()` creates a new key pair (the modern Ed25519 kind)
  in `~/.ssh`, and by default registers its public half with your
  account. It never overwrites a key that already exists.

- `git.ssh_key_add()` registers a key you already have (just the
  *public* half is ever sent) with your account on GitHub or GitLab. It
  checks first whether the server already knows it.

- `git.ssh_test()` checks that signing in with the key works, and says
  who the server thinks you are.

After that, use SSH addresses for your remotes, or switch an existing
remote over with
[`git.remote_protocol()`](https://andrew-farrey.github.io/easygit/reference/git.remote_rename.md).

## The private key

The private key file never leaves your computer and easygit never prints
it. By default it has no passphrase, so the file's permissions are what
protect it: the same level of protection as a token kept in `.Renviron`.
Use `passphrase = TRUE` to protect it with a passphrase you type at a
hidden prompt. On a shared computer, the passphrase is briefly visible
to other users in the system's process list while the key is made; on
shared servers, prefer HTTPS with
[`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md).

## What it needs

The `ssh-keygen` and `ssh` programs, which come with Git for Windows,
macOS and Linux. GitHub needs a token with the `admin:public_key`
permission to register keys (or `write:public_key`); GitLab needs `api`.
[`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
explains permission problems if the server refuses.

## See also

Other provider:
[`git.browse()`](https://andrew-farrey.github.io/easygit/reference/git.browse.md),
[`git.group_new()`](https://andrew-farrey.github.io/easygit/reference/git.group_new.md),
[`git.project()`](https://andrew-farrey.github.io/easygit/reference/git.project.md),
[`git.project_new()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md),
[`git.remote_use()`](https://andrew-farrey.github.io/easygit/reference/git.remote_use.md),
[`git.sitrep()`](https://andrew-farrey.github.io/easygit/reference/git.sitrep.md)

## Examples

``` r
if (FALSE) { # \dontrun{
git.ssh_key_new("github.com")
git.remote_protocol("origin", "ssh")
git.ssh_test("github.com")
} # }
```
