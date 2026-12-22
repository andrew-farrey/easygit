# Compare patches and copy a single commit between branches

Use `git.cherry()` to see which changes on `head` have already reached
`upstream`, even under different commit IDs. Use `git.cherry_pick()` to
apply one change to the branch you currently have checked out.

## Usage

``` r
git.cherry(upstream = NULL, head = "HEAD", limit = NULL, repo = ".")

git.cherry_pick(commit, confirm = TRUE, repo = ".")
```

## Arguments

- upstream:

  Branch, tag or commit to compare against. Defaults to the current
  branch's configured upstream. Supply a name such as `"main"` if the
  branch has no upstream.

- head:

  Source branch or commit. Defaults to the current checkout.

- limit:

  Optional lower boundary on the source history. Excludes that commit
  and its ancestors from the candidates.

- repo:

  Path inside the local repository.

- commit:

  One full or abbreviated commit ID, branch, tag or revision such as
  `"feature~1"`. A branch name selects only its tip. Ranges and merge
  commits are unsupported.

- confirm:

  Ask before applying the change. Scripts must explicitly set this to
  `FALSE` after reviewing the selection.

## Value

`git.cherry()` invisibly returns a tibble with character columns `sign`,
`commit` (full ID), `subject` and a logical `equivalent` column.
`git.cherry_pick()` invisibly returns `TRUE` after committing locally or
`FALSE` if Git paused for conflicts or an empty change.

## Details

Both commands require the Git program on PATH and work locally. Run
[`git.fetch()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
first to refresh remote-tracking names.

### Reading the comparison

`git.cherry("main", "feature")` lists non-merge commits reachable from
feature but absent from main's history. Git marks a commit with `-` if
it finds an equivalent patch on the other side of the divergence and
with `+` otherwise. Shared commits disappear from the list altogether.
Git ignores whitespace and line numbers when comparing patches. A
squash, manual edit or conflict resolution can change the match. A later
revert can also undo a matched change. Inspect the diff before deciding.

### Applying a change

Switch to the destination with
[`git.switch()`](https://andrew-farrey.github.io/easygit/reference/git.branch.md)
and save or stash tracked edits first. Move untracked files (including
ignored files) out of the way if the patch adds a file at the same path.
The preview shows the source, destination and file statistics. Git keeps
the original author and message and normally creates a new ID. The
source branch stays in place. Review
[`git.history()`](https://andrew-farrey.github.io/easygit/reference/git.history.md)
and test the result before using
[`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md).

If Git stops, inspect
[`git.conflicts()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md).
Resolve the files with
[`git.resolve()`](https://andrew-farrey.github.io/easygit/reference/git.resolve.md)
or edit and stage them with
[`git.stage()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md),
then call
[`git.continue()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md).
Use
[`git.abort()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md)
to abandon the pick, including when the change is already present and
Git stops with an empty patch.

## See also

Other branching:
[`git.branch()`](https://andrew-farrey.github.io/easygit/reference/git.branch.md),
[`git.branch_delete_remote()`](https://andrew-farrey.github.io/easygit/reference/git.branch_delete_remote.md),
[`git.continue()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md),
[`git.merge()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md),
[`git.resolve()`](https://andrew-farrey.github.io/easygit/reference/git.resolve.md)

## Examples

``` r
if (nzchar(Sys.which("git"))) {
  repo <- git.sandbox()
  git.branch_new("feature", repo = repo)
  writeLines("rate <- cases / population", file.path(repo, "rate.R"))
  git.commit("Correct the denominator", repo = repo)
  git.switch("main", repo = repo)
  changes <- git.cherry("main", "feature", repo = repo)
  git.cherry_pick(changes$commit[[1]], confirm = FALSE, repo = repo)
}
#> ✔ Created and switched to feature.
#> ✔ Committed 0b01ade on your computer: Correct the denominator (1 file)
#> ℹ This repository has no remote yet, so it only exists on this computer.
#> ✔ Switched to main.
#> feature compared with main (+ new patch, - equivalent patch)
#> + 0b01ade Correct the denominator
#> 
#> ── Cherry-pick onto main ──
#> 
#> 0b01ade Correct the denominator
#> 
#>  rate.R | 1 +
#>  1 file changed, 1 insertion(+)
#> ✔ Committed locally on main. Run `git.push()` to share it.
```
