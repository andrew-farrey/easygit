# Keep a fork current, and try out a teammate's request

- `git.fork_sync()` brings the original project's new commits into your
  fork. Forks fall behind: the original keeps moving while your copy
  sits still. It adds an `upstream` remote for the original if you do
  not have one (found by asking the server), fetches, and fast-forwards
  your current branch. It never makes a merge commit; if your branch has
  its own commits it stops and explains, because the rule for forks is
  to keep `main` clean and do your own work on branches.

- `git.mr_checkout()` downloads someone's merge request (GitLab) or pull
  request (GitHub) as a local branch, so you can run and review the
  code. `git.pr_checkout()` is the same command with the GitHub name.

## Usage

``` r
git.fork_sync(upstream = "upstream", push = FALSE, confirm = TRUE, repo = ".")

git.mr_checkout(id, remote = NULL, repo = ".")

git.pr_checkout(id, remote = NULL, repo = ".")
```

## Arguments

- upstream:

  Name of the remote for the original project.

- push:

  Also push the updated branch to your fork (`origin`).

- confirm:

  Set to `FALSE` to skip the confirmation question (scripts).

- repo:

  Path to the repository.

- id:

  The request number (GitLab's `!12` and GitHub's `#12` are both `12`),
  or its exact title in quotes.

- remote:

  Remote that holds the requests (the project they were made on). `NULL`
  chooses as other commands do.

## Value

`git.fork_sync()` invisibly returns `TRUE` when the branch moved and
`FALSE` when it was already current. `git.mr_checkout()` invisibly
returns the new branch's name.

## Limits

Running `git.mr_checkout()` again brings in the author's new commits. If
you have committed on that branch and the author has too, your branch is
left as it is and you are told how to combine them.

`git.mr_checkout()` fetches the request's code; it does not set things
up to push *back into someone else's fork*. To suggest changes to a
request, open a new request against their branch, or comment on theirs.

## See also

Other collaboration:
[`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md),
[`git.remote()`](https://andrew-farrey.github.io/easygit/reference/git.remote.md),
[`git.remote_rename()`](https://andrew-farrey.github.io/easygit/reference/git.remote_rename.md)

## Examples

``` r
if (FALSE) { # \dontrun{
git.fork_sync()
git.mr_checkout(12) # review merge request 12 locally
} # }
```
