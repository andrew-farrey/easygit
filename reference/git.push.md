# Share and receive work: push, pull and fetch

- `git.push()` uploads your local commits to the remote (GitHub, GitLab,
  ...).

- `git.pull()` downloads new commits from the remote and brings them in.

- `git.fetch()` only *looks*: it downloads information about new remote
  commits without changing any of your files.

## Usage

``` r
git.push(
  remote = NULL,
  force = FALSE,
  confirm = TRUE,
  if_behind = c("ask", "merge", "rebase", "stop"),
  repo = "."
)

git.fetch(remote = NULL, repo = ".")

git.pull(
  merge = FALSE,
  rebase = FALSE,
  remote = NULL,
  confirm = TRUE,
  stash = FALSE,
  repo = "."
)
```

## Arguments

- remote:

  Name of the remote (usually `"origin"`). `NULL` uses the branch's own
  remote.

- force:

  Push even if it overwrites commits on the remote. Dangerous. easygit
  first lists the commits on the server that would be removed, asks
  twice, and refuses if anyone pushes to the branch before the push
  happens (the protection Git calls `--force-with-lease`).

- confirm:

  Set to `FALSE` to skip confirmation questions (scripts).

- if_behind:

  For `git.push()`: what to do when the remote has commits you do not
  have. `"ask"` (the default) shows both sides and asks; `"merge"` and
  `"rebase"` combine them without asking (a rebase still confirms unless
  `confirm = FALSE`); `"stop"` refuses, as older versions did. When
  nobody is there to answer, `"ask"` behaves like `"stop"`.

- repo:

  Path to the repository.

- merge:

  For `git.pull()`: when your branch and the remote have both moved on,
  combine them with a merge commit.

- rebase:

  For `git.pull()`: when your branch and the remote have both moved on,
  replay your unpushed commits on top of the remote's instead.

- stash:

  For `git.pull()`: if you have uncommitted edits, set them aside first,
  pull, then put them back (see
  [`git.stash()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md)).
  If they clash with the new commits, easygit tells you and keeps them
  safe on the stash shelf.

## Value

`git.push()` and `git.pull()` invisibly return `TRUE` when something was
transferred and `FALSE` when there was nothing to do (or, for
`git.pull()`, when it stopped to ask you to choose, or conflicts need
your attention). `git.fetch()` invisibly returns the number of new
commits waiting on the remote.

## Details

`git.pull()` is deliberately cautious. It only fast-forwards (adds the
remote's new commits on top of yours) unless the two of you have both
moved on, in which case it asks how to combine the work: a merge
(`merge = TRUE`) or a rebase (`rebase = TRUE`). It never resolves
conflicts for you.

`git.push()` refuses to overwrite remote work. Forced pushes
(`force = TRUE`) rewrite shared history, so they require a double
confirmation.

## When the remote has changes you do not have

The most common snag in shared work: someone (a teammate, a CI job, or
you on another computer) pushed to the branch after you last pulled, and
you have committed in the meantime. Your copy and the remote have
*diverged*. Git will not let you push, because that would throw their
work away.

`git.push()` and
[`git.commit_push()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
deal with it on the spot. They show you both sides (what is new on the
remote, and what you have not pushed), ask how to combine them, do it,
and then push, all in one go:

- **Merge** (the safe choice): keeps both histories and adds a merge
  commit.

- **Rebase** (the tidy choice): replays your unpushed commits on top of
  the remote's, so the history stays a straight line. Your commits get
  new ids, which is fine because nobody else has them yet.

If the two sides changed the same lines, easygit stops and helps you fix
the conflict
([`git.continue()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md));
nothing is lost, and
[`git.abort()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md)
puts everything back. To skip the question in a script, set `if_behind`.

## See also

[`git.merge()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md)
and
[`git.rebase()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md)
for combining branches, and
[`git.undo()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
to take back a pull or push-time merge you regret.

Other collaboration:
[`git.fork_sync()`](https://andrew-farrey.github.io/easygit/reference/git.fork_sync.md),
[`git.remote()`](https://andrew-farrey.github.io/easygit/reference/git.remote.md),
[`git.remote_rename()`](https://andrew-farrey.github.io/easygit/reference/git.remote_rename.md)

## Examples

``` r
# A sandbox with a local "remote" so we can practice safely
repo <- git.sandbox(remote = TRUE)
writeLines("x <- 1", file.path(repo, "analysis.R"))
git.commit("Add analysis", repo = repo)
#> ✔ Committed 29f4311 on your computer: Add analysis (1 file)
#> ℹ Saved locally only. Nothing has been sent to the remote yet. Run `git.push()` to share it.
git.push(repo = repo)
#> ℹ Pushing 1 commit to origin/main:
#> • 29f4311 Add analysis
#> ✔ Pushed to origin/main. Your commits are now shared.
git.pull(repo = repo)
#> ✔ Already up to date.
```
