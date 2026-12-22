# How easygit Protects Your Work

Git can lose work in ways that are hard to undo, so easygit is cautious
by default. It never silently overwrites history, discards changes, or
resolves conflicts. This page describes each safeguard so you know what
to expect.

## 1. Preview Before Consequential Actions

Before a push or a merge, easygit lists the commits involved.

``` r

writeLines("x <- 1", "a.R")
git.commit("Add a")
#> ✔ Committed b22d4c9 on your computer: Add a (1 file)
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.
git.push()
#> ℹ Pushing 1 commit to origin/main:
#> • b22d4c9 Add a
#> ✔ Pushed to origin/main. Your commits are now shared.
```

## 2. Commits and Pushes Are Never Confused

After every commit easygit says it is **local only**.
[`git.status()`](https://andrew-farrey.github.io/easygit/reference/git.status.md)
and
[`git.history()`](https://andrew-farrey.github.io/easygit/reference/git.history.md)
flag commits that have not been pushed, so you always know what exists
only on your computer.

``` r

writeLines("x <- 2", "b.R")
git.commit("Add b")
#> ✔ Committed 5fa225c on your computer: Add b (1 file)
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.
git.history(n = 2)
#> 5fa225c  just now      Easy Git          Add b  [local only]
#> b22d4c9  just now      Easy Git          Add a
#> 
#> ℹ Commits marked local only are saved on your computer. Run `git.push()` to share them.
```

## 3. Secrets Are Not Committed

A leaked token in a Git history is hard to clean up. When easygit stages
files for you it skips anything that looks like a secret:

- R secrets and state: `.Renviron`, `.Rprofile`, `.Rhistory`, `.RData`,
  `.httr-oauth`
- environment files: `.env`, `.env.local`, `.netrc`
- keys and certificates: `id_rsa`, `*.pem`, `*.key`, `*.p12`, `*.pfx`
- anything with `token`, `secret`, `password` or `credential` in the
  name

This includes files **inside brand-new folders**, which Git itself
reports as a single entry.

``` r

dir.create("config")
writeLines("ok: true", "config/settings.yml")
writeLines("TOKEN=abc123", "config/.Renviron")
git.commit("Add config")
#> Warning: Skipped 1 file that looks like secrets: config/.Renviron
#> ℹ To commit one anyway, name it in `files` and set `allow_risky = TRUE`.
#> ✔ Committed 1a2e096 on your computer: Add config (1 file)
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.
```

If you name a secret on purpose, easygit still refuses unless you also
pass `allow_risky = TRUE`:

``` r

try(git.commit("Oops", files = "config/.Renviron"))
#> Error in commit_changes(message, files, all, allow_risky, files_only,  : 
#>   easygit will not stage files that look like secrets: config/.Renviron
#> ℹ Add them to .gitignore instead, or use `allow_risky = TRUE` if you are sure.
```

### Secrets Inside Ordinary Files

A token does not have to be in a file called `.Renviron`. People paste
one into `analysis.R` to get something working and forget it is there.
So before every commit easygit also reads the lines you are about to
save, whatever the file is called, and looks for passwords, tokens and
keys: a GitHub or GitLab token, an AWS key, a private key,
`password <- "..."`, a `NAME=value` settings line, or a password written
into a web address.

Why this matters: Git remembers everything it has ever saved. A secret
that is committed stays in the history even after you delete it from the
file, and once it is pushed, anyone who can see the project can read it.

``` r

writeLines('db_password <- "hunter2hunter2"', "analysis.R")
git.commit("Add analysis")
#> Warning: Skipped 1 file that looks like secrets: config/.Renviron
#> ℹ To commit one anyway, name it in `files` and set `allow_risky = TRUE`.
#> Error in `git.commit()`:
#> ! Nothing was committed: 1 place in what you are about to commit looks
#>   like a password, token or key.
#> ✖ analysis.R, line 1: password or token
#> ℹ Git remembers everything it has ever saved. A secret that is committed stays
#>   in the history even after you delete it, and once it is pushed anyone who can
#>   see the project can read it.
#> ℹ Replace each one with a lookup such as `Sys.getenv("NAME")`, and keep the
#>   real value in your .Renviron file, which easygit never commits.
#> ℹ If these are not real secrets, run the command again with `allow_risky =
#>   TRUE`.
#> ℹ Files you staged yourself stay staged. After editing one, run `git.add()` to
#>   stage the fix, or `git.unstage()` to take it out.
```

easygit shows the file and line, but never the secret. Nothing is
committed. At the console you can answer yes to commit anyway; in a
script it stops.

To fix it, keep the value out of the file. Look it up instead, and put
the real value in your `~/.Renviron` file, which easygit never commits:

``` r

token <- Sys.getenv("GITHUB_PAT")
```

Placeholders such as `"your-token-here"` and lookups such as
[`Sys.getenv()`](https://rdrr.io/r/base/Sys.getenv.html) are not
flagged. If something is flagged that is not a secret, or you really do
mean to commit it, `allow_risky = TRUE` skips both secret checks for
that one commit. The scan reads only lines you are adding, so a secret
already in your history is not reported again. If a real secret has
already been committed, treat it as exposed: create a new token or
password and revoke the old one, because deleting the line later does
not remove it from the history.

The better fix is to list such files in `.gitignore` so they never show
up.

## 4. Destructive Actions Ask First

| Action | What easygit does |
|----|----|
| `git.discard("file")` | Shows the files, asks yes/no |
| [`git.discard()`](https://andrew-farrey.github.io/easygit/reference/git.discard.md) (everything) | Asks yes/no, then makes you type `I understand` |
| [`git.branch_delete()`](https://andrew-farrey.github.io/easygit/reference/git.branch.md) of a merged branch | Asks yes/no |
| `git.branch_delete(force = TRUE)` of an **unmerged** branch | Double confirmation |
| `git.push(force = TRUE)` | Lists the server commits that would be removed, double confirmation, and refuses if the server branch changes before the update |
| [`git.restore()`](https://andrew-farrey.github.io/easygit/reference/git.amend.md) over uncommitted edits (a file, a folder or a pattern) | Lists the files whose edits would be lost, asks yes/no |
| [`git.branch_delete_remote()`](https://andrew-farrey.github.io/easygit/reference/git.branch_delete_remote.md) | Asks yes/no; lists unmerged commits, and asks twice if no local branch of yours holds them. Refuses deletion if the branch changes |
| `git.mr_merge(delete_branch = TRUE)` on GitHub | Says which branch it will delete; leaves a fork’s branch alone |
| [`git.rebase()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md), or choosing rebase in [`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md) / [`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md) | Asks; double confirmation if commits are already on the remote |
| [`git.undo()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md), [`git.revert()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md), [`git.reset()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md) | Show what will change, ask yes/no |
| `git.reset(mode = "hard")` | Double confirmation (throws away file changes) |
| [`git.abort()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md), [`git.merge_abort()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md), [`git.stash_drop()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md), [`git.auth_remove()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md) | Ask yes/no |

A confirmation looks like this (with an occasional quip, because the
point is to make you pause):

    ! This will permanently throw away your uncommitted edits to the files below.
    • analysis.R
    ✖ There is no Ctrl+Z for this one.
    Continue? [y/N] y
    Type 'I understand' to proceed:

### In Scripts

Nobody can answer a question in a script or scheduled job, so easygit
**refuses** rather than guessing:

``` r

writeLines("oops", "a.R")
try(git.discard("a.R"))
#> Error in git.discard("a.R") : 
#>   This would permanently throw away your uncommitted edits to the files
#> below, so easygit needs a human to confirm.
#> ℹ Run it in an interactive session, or add `confirm = FALSE` if you are
#>   certain.
```

When you are certain, say so explicitly with `confirm = FALSE`:

``` r

git.discard("a.R", confirm = FALSE)
#> ✔ Restored 1 file to the last commit.
```

## 5. Nothing Is Merged or Resolved Behind Your Back

- [`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
  only **fast-forwards** by itself. If you and the remote have both
  moved on, it shows you both sides and asks whether to merge or rebase
  (`git.pull(merge = TRUE)` or `git.pull(rebase = TRUE)` answer in
  advance).
- [`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
  never overwrites the remote’s commits. When the remote has commits you
  lack, it offers to combine the two (merge or rebase) and then pushes;
  in a script it stops and explains instead.
- [`git.merge()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md),
  [`git.rebase()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md)
  and the combining done by
  [`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
  and
  [`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
  refuse to start with uncommitted changes, because they could be
  tangled into the result. Commit or
  [`git.stash()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md)
  first.
- Merge and rebase conflicts are listed and left for you.
  [`git.abort()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md)
  always takes you back to where you started, and
  [`git.continue()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md)
  refuses to finish while a file still has conflict markers in it.
- If you regret a commit, pull, merge or rebase,
  [`git.undo()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
  takes it back;
  [`git.revert()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
  safely cancels one you already pushed. See
  [`vignette("undo")`](https://andrew-farrey.github.io/easygit/articles/undo.md).

## 6. Credentials Stay Out of Your Project

- Tokens are stored by your operating system’s credential manager
  through Git’s own credential system, shared with your other Git tools.
- Tokens are **never printed**, never written to a project file and
  cannot be passed as a function argument (which would end up in
  `.Rhistory`).
- [`git.auth_status()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
  reports whether credentials exist and work, not what they are.

See
[`vignette("authentication")`](https://andrew-farrey.github.io/easygit/articles/authentication.md).

## 7. Failures Explain Themselves

Errors from Git are translated into plain language with a next step:

    ✖ Could not push to the remote.
    x remote: Invalid username or password.
    i This looks like a sign-in problem. Run `git.auth()` to set up or refresh your credentials.

## What easygit Will Not Do

- It will not delete files that Git does not track (untracked files are
  left alone by
  [`git.discard()`](https://andrew-farrey.github.io/easygit/reference/git.discard.md)).
- It will not upload anything until you call
  [`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
  or
  [`git.commit_push()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md).
- It will not rewrite history without asking.
