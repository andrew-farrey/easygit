# Save your work: stage, commit, and (optionally) push

A *commit* is a saved snapshot of your project that lives on **your
computer**. Nothing is shared with anyone until you push (see
[`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)).

## Usage

``` r
git.commit(
  message,
  files = NULL,
  all = FALSE,
  allow_risky = FALSE,
  files_only = getOption("easygit.files_only", FALSE),
  repo = "."
)

git.commit_push(
  message,
  files = NULL,
  all = FALSE,
  allow_risky = FALSE,
  remote = NULL,
  if_behind = c("ask", "merge", "rebase", "stop"),
  files_only = getOption("easygit.files_only", FALSE),
  repo = "."
)

git.stage(files = NULL, allow_risky = FALSE, repo = ".")

git.add(files = NULL, allow_risky = FALSE, repo = ".")

git.unstage(files = NULL, repo = ".")
```

## Arguments

- message:

  A short description of what you changed, in quotes, for example
  `"Updated analysis"`.

- files:

  Optional character vector of files or folders (relative to the
  repository root) to include. `NULL` means "everything that changed".

- all:

  If `TRUE`, stage everything that changed even if some files are
  already staged.

- allow_risky:

  If `TRUE`, skip both secret checks for this commit: allow files whose
  names look like secrets, and do not scan their contents. Use it only
  when you are sure.

- files_only:

  Only matters when you name `files`. By default, anything you had
  already staged comes along with the files you name, and easygit tells
  you which files those were. Set `files_only = TRUE` to make `files`
  binding: if anything staged is outside `files`, easygit refuses before
  changing anything and names the extra files. Set it for every session
  with `options(easygit.files_only = TRUE)`, for example in your
  `.Rprofile`.

- repo:

  Path to the repository.

- remote:

  Remote to push to (`git.commit_push()` only). `NULL` uses the branch's
  own remote.

- if_behind:

  What `git.commit_push()` does when the remote has commits you do not
  have: `"ask"` (the default) shows both sides and asks how to combine
  them, then pushes; `"merge"` or `"rebase"` do so without asking;
  `"stop"` refuses. See
  [`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md).

## Value

`git.commit()` and `git.commit_push()` invisibly return an
`easygit_commit` object (id, message and files), or `NULL` when there
was nothing to commit. `git.stage()` or `git.add()`, and
`git.unstage()`, invisibly return the files they changed.

## Details

- `git.commit()` saves a snapshot. With no `files`, it commits
  everything that changed (new, edited and deleted files), unless you
  already staged specific files with `git.stage()` or `git.add()`, in
  which case only those are committed. With `files`, those files are
  committed along with anything you had already staged; see `files_only`
  to commit the named files alone.

- `git.commit_push()` commits and then pushes in one step.

- `git.stage()` or `git.add()`, and `git.unstage()`, choose exactly
  which files go into the next commit, like checking and clearing the
  Staged boxes in the RStudio Git pane. Most people never need them. The
  two staging names are the same command; `git.add()` is the name Git
  itself uses.

**Secrets are protected, twice.** First, files such as `.Renviron`,
`.env`, `.Rhistory`, `.RData`, private keys and anything with "token",
"secret" or "password" in the name are never added automatically. They
are skipped with a warning. Second, before every commit easygit reads
the lines you are about to save and looks for passwords, access tokens
and keys inside them (a GitHub or GitLab token, an AWS key, a private
key, `password <- "..."`, a password inside a web address, and similar).
This catches a secret pasted into an ordinary file such as `analysis.R`,
and files you staged yourself. It reads only lines you are adding, so a
secret already in your history is not reported again, and very long
lines are checked only up to their first 2000 characters.

Why so careful? Git remembers everything it has ever saved. A secret
that is committed stays in the history even after you delete it from the
file, and once it is pushed, anyone who can see the project can read it.
If the scan finds something, easygit shows the file and line (never the
secret itself), commits nothing, and asks what to do: at the console you
can answer yes to commit anyway; in a script it stops. To fix it,
replace the value with `Sys.getenv("NAME")` and keep the real value in
your `.Renviron` file. If it is a false alarm, or you really mean it,
add `allow_risky = TRUE` (think twice!), which turns off both checks for
that commit.

## See also

Other saving work:
[`git.amend()`](https://andrew-farrey.github.io/easygit/reference/git.amend.md),
[`git.discard()`](https://andrew-farrey.github.io/easygit/reference/git.discard.md),
[`git.release()`](https://andrew-farrey.github.io/easygit/reference/git.release.md),
[`git.stash()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md),
[`git.tag()`](https://andrew-farrey.github.io/easygit/reference/git.tag.md)

## Examples

``` r
repo <- git.sandbox()
writeLines("x <- 1", file.path(repo, "analysis.R"))
git.commit("Add analysis script", repo = repo)
#> ✔ Committed 76559e7 on your computer: Add analysis script (1 file)
#> ℹ This repository has no remote yet, so it only exists on this computer.
git.history(repo = repo)
#> 76559e7  just now      Easy Git          Add analysis script
#> a0d4c20  just now      Easy Git          Start the practice project
```
