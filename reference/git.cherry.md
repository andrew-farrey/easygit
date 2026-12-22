# Compare patches and copy commits between branches

Use `git.cherry()` to see which changes on `head` have already reached
`upstream`, even under different commit IDs. Use `git.cherry_pick()` to
apply selected changes to the branch you currently have checked out.

## Usage

``` r
git.cherry(upstream = NULL, head = "HEAD", limit = NULL, repo = ".")

git.cherry_pick(commit, confirm = TRUE, repo = ".", mainline = NULL)

git.cherry_skip(confirm = TRUE, repo = ".")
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

  Character vector of full or abbreviated commit IDs, branches, tags,
  revisions such as `"feature~1"`, or two-dot ranges. A branch name
  selects only its tip. Entries are applied in the order supplied.

- confirm:

  Ask before applying the sequence or skipping a commit. Scripts must
  explicitly set this to `FALSE` after reviewing the selection.

- mainline:

  For a single merge commit, the positive whole number of the parent to
  use as the baseline. See
  [`git.parents()`](https://andrew-farrey.github.io/easygit/reference/git.parents.md).
  Leave this `NULL` for ordinary commits.

## Value

`git.cherry()` invisibly returns a tibble with character columns `sign`,
`commit` (full ID), `subject` and a logical `equivalent` column.
`git.cherry_pick()` and `git.cherry_skip()` invisibly return `TRUE` when
the sequence finishes and `FALSE` when Git pauses for your attention.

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

### Choosing commits

- `c("feature~2", "feature")` copies two commits and omits the one
  between them. List prerequisites first. Easygit does not reorder your
  vector.

- `"A..B"` selects commits reachable from B except A and its ancestors.
  Git expands each range in reverse topological order, parents first. On
  a linear branch this starts just after A and ends at B.

- `"A^..B"` includes A on a linear branch if A has a parent. For a root
  commit, use its ID explicitly. `"feature~3..feature"` selects the last
  three commits on a linear branch.

- `c("fix", "main..feature")` inserts the range after the tip of fix.
  All names are resolved before the first pick, including `HEAD`.

Both endpoints are required. An empty range, three-dot range, unknown
revision, repeated ID (including overlapping ranges) or merge in a range
or vector stops the whole request before any commit is applied. Two
different IDs can still carry equivalent changes. Check `git.cherry()`
for these.

### Copying a merge

Supply one merge ID directly. For a merge M with parents A and B,
`mainline = 1` replays the changes from A to M, while `mainline = 2`
replays the changes from B to M. The result is one ordinary commit,
including any conflict resolutions in that difference. The original
branches and their ancestry stay separate.

For two parents, an interactive session offers a choice when `mainline`
is omitted. Press Enter to cancel. Scripts and calls with
`confirm = FALSE` must supply the number. A merge with more than two
parents requires an explicit number and double confirmation
interactively. Review the parent-specific preview before accepting. For
example, `git.cherry_pick("M", mainline = 1)` corresponds to
`git cherry-pick -m 1 M`.

### Applying changes

Switch to the destination with
[`git.switch()`](https://andrew-farrey.github.io/easygit/reference/git.branch.md)
and save or stash tracked edits first. Move untracked files (including
ignored files) out of the way if the patch adds a file at the same path.
The preview shows the destination and file statistics for every commit.
Confirm once for the entire sequence. Each successful pick creates a
separate local commit. Git keeps the original author and message and
normally creates a new ID. The source branch stays in place. Review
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
[`git.continue()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md)
to finish that commit and resume the remaining picks. Git can stop more
than once. Avoid unrelated edits while paused.

If the change is already present, Git may stop on an empty patch.
`git.cherry_skip()` discards the current attempt, including conflict
edits, keeps earlier successful picks and resumes the remaining
sequence.
[`git.abort()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md)
instead restores the starting point of the entire active sequence,
undoing earlier picks in this call. After the sequence finishes, review
[`git.history()`](https://andrew-farrey.github.io/easygit/reference/git.history.md)
and use
[`git.revert()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
to reverse published changes.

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
  writeLines("units <- 'per person'", file.path(repo, "units.R"))
  git.commit("Document rate units", repo = repo)
  git.switch("main", repo = repo)
  changes <- git.cherry("main", "feature", repo = repo)
  git.cherry_pick(changes$commit, confirm = FALSE, repo = repo)
  # Equivalently, before either pick, use the range "main..feature".
}
#> ✔ Created and switched to feature.
#> ✔ Committed f8689c8 on your computer: Correct the denominator (1 file)
#> ℹ This repository has no remote yet, so it only exists on this computer.
#> ✔ Committed 9bdb4e7 on your computer: Document rate units (1 file)
#> ℹ This repository has no remote yet, so it only exists on this computer.
#> ✔ Switched to main.
#> feature compared with main (+ new patch, - equivalent patch)
#> + f8689c8 Correct the denominator
#> + 9bdb4e7 Document rate units
#> 
#> ── Cherry-pick 2 commits onto main ──
#> 
#> f8689c8 Correct the denominator
#> 
#>  rate.R | 1 +
#>  1 file changed, 1 insertion(+)
#> 9bdb4e7 Document rate units
#> 
#>  units.R | 1 +
#>  1 file changed, 1 insertion(+)
#> ✔ Cherry-pick finished locally. Review `git.history()` before sharing with `git.push()`.
```
