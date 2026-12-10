# How easygit protects your work

Git can lose work in ways that are hard to undo, so easygit is cautious
by default. It never silently overwrites history, discards changes, or
resolves conflicts. This page describes each safeguard so you know what
to expect.

## 1. Preview before consequential actions

Before a push or a merge, easygit lists the commits involved.

``` r

writeLines("x <- 1", "a.R")
git.commit("Add a")
#> ✔ Committed dbee397 on your computer: Add a (1 file)
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.
git.push()
#> ℹ Pushing 1 commit to origin/main:
#> • dbee397 Add a
#> ✔ Pushed to origin/main. Your commits are now shared.
```

## 2. Commits and pushes are never confused

After every commit easygit says it is **local only**.
[`git.status()`](https://andrew-farrey.github.io/easygit/reference/git.status.md)
and
[`git.history()`](https://andrew-farrey.github.io/easygit/reference/git.history.md)
flag commits that have not been pushed, so you always know what exists
only on your computer.

``` r

writeLines("x <- 2", "b.R")
git.commit("Add b")
#> ✔ Committed d1fd8d2 on your computer: Add b (1 file)
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.
git.history(n = 2)
#> d1fd8d2  just now      Easy Git          Add b  [local only]
#> dbee397  just now      Easy Git          Add a
#> 
#> ℹ Commits marked local only are saved on your computer. Run `git.push()` to share them.
```

## 3. Secrets are not committed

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
#> ✔ Committed 6bcd14d on your computer: Add config (1 file)
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.
```

If you name a secret on purpose, easygit still refuses unless you also
pass `allow_risky = TRUE`:

``` r

try(git.commit("Oops", files = "config/.Renviron"))
#> Error in commit_changes(message, files, all, allow_risky, repo, chained = FALSE) : 
#>   easygit will not stage files that look like secrets: config/.Renviron
#> ℹ Add them to .gitignore instead, or use `allow_risky = TRUE` if you are sure.
```

The better fix is to list such files in `.gitignore` so they never show
up.

## 4. Destructive actions ask first

| Action | What easygit does |
|----|----|
| `git.discard("file")` | Shows the files, asks yes/no |
| [`git.discard()`](https://andrew-farrey.github.io/easygit/reference/git.discard.md) (everything) | Asks yes/no, then makes you type `I understand` |
| [`git.branch_delete()`](https://andrew-farrey.github.io/easygit/reference/git.branch.md) of a merged branch | Asks yes/no |
| `git.branch_delete(force = TRUE)` of an **unmerged** branch | Double confirmation |
| `git.push(force = TRUE)` | Double confirmation (rewrites shared history) |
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

### In scripts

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

## 5. Nothing is merged or resolved behind your back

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

## 6. Credentials stay out of your project

- Tokens are stored by your operating system’s credential manager
  through Git’s own credential system, shared with your other Git tools.
- Tokens are **never printed**, never written to a project file and
  cannot be passed as a function argument (which would end up in
  `.Rhistory`).
- [`git.auth_status()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
  reports whether credentials exist and work, not what they are.

See
[`vignette("authentication")`](https://andrew-farrey.github.io/easygit/articles/authentication.md).

## 7. Failures explain themselves

Errors from Git are translated into plain language with a next step:

    ✖ Could not push to the remote.
    x remote: Invalid username or password.
    i This looks like a sign-in problem. Run `git.auth()` to set up or refresh your credentials.

## What easygit will not do

- It will not delete files that Git does not track (untracked files are
  left alone by
  [`git.discard()`](https://andrew-farrey.github.io/easygit/reference/git.discard.md)).
- It will not upload anything until you call
  [`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
  or
  [`git.commit_push()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md).
- It will not rewrite history without asking.
