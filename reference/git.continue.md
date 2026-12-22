# Finish or abandon a merge, rebase, revert or cherry-pick

When Git cannot combine two sets of changes by itself (a *conflict*), it
stops half way and waits for you.
[`git.status()`](https://andrew-farrey.github.io/easygit/reference/git.status.md)
says so, and these two commands are the way out:

## Usage

``` r
git.continue(repo = ".")

git.abort(confirm = TRUE, repo = ".")
```

## Arguments

- repo:

  Path to the repository.

- confirm:

  Set to `FALSE` to skip the confirmation question (scripts).

## Value

Both invisibly return `TRUE` when they did something and `FALSE` when
there was nothing in progress or conflicts remain.

## Details

- `git.continue()` finishes the job once you have fixed every conflict.

- `git.abort()` abandons it and puts everything back the way it was
  before you started.

They work for a merge
([`git.merge()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md),
`git.pull(merge = TRUE)`), a rebase
([`git.rebase()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md),
`git.pull(rebase = TRUE)`), a revert
([`git.revert()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md))
or a cherry-pick
([`git.cherry_pick()`](https://andrew-farrey.github.io/easygit/reference/git.cherry.md)).
Continuing a cherry-pick also applies the remaining commits until Git
finishes or stops again.
[`git.cherry_skip()`](https://andrew-farrey.github.io/easygit/reference/git.cherry.md)
discards the current attempt and resumes. Aborting undoes all picks in
the active sequence.

**Fixing a conflict, step by step**

The quickest way is
[`git.resolve()`](https://andrew-farrey.github.io/easygit/reference/git.resolve.md),
which asks which version to keep at each clash and stages the result. To
do it by hand instead:

1.  Run
    [`git.conflicts()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md)
    to list the files.

2.  Open each file. Git has marked the clashing lines like this:

        <<<<<<< yours
        the line as you wrote it
        =======
        the line as the other side wrote it
        >>>>>>> theirs

    Edit the file so it holds exactly what you want, and delete the
    three marker lines.

3.  Run
    [`git.stage()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
    or
    [`git.add()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
    to tell Git the file is sorted out.

4.  When every file is done, run `git.continue()`.

`git.continue()` will not carry on while any file still lists a conflict
or still contains the marker lines, so a half-fixed file cannot be
committed by accident.

## See also

Other branching:
[`git.branch()`](https://andrew-farrey.github.io/easygit/reference/git.branch.md),
[`git.branch_delete_remote()`](https://andrew-farrey.github.io/easygit/reference/git.branch_delete_remote.md),
[`git.cherry()`](https://andrew-farrey.github.io/easygit/reference/git.cherry.md),
[`git.merge()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md),
[`git.resolve()`](https://andrew-farrey.github.io/easygit/reference/git.resolve.md)

## Examples

``` r
# Two branches that edit the same line
repo <- git.sandbox()
git.branch_new("feature", repo = repo)
#> ✔ Created and switched to feature.
writeLines("feature version", file.path(repo, "README.md"))
git.commit("Feature edit", repo = repo)
#> ✔ Committed 2f83eef on your computer: Feature edit (1 file)
#> ℹ This repository has no remote yet, so it only exists on this computer.
git.switch("main", repo = repo)
#> ✔ Switched to main.
writeLines("main version", file.path(repo, "README.md"))
git.commit("Main edit", repo = repo)
#> ✔ Committed cd47ef5 on your computer: Main edit (1 file)
#> ℹ This repository has no remote yet, so it only exists on this computer.
git.merge("feature", repo = repo) # stops on the conflict
#> ℹ Merging feature into main: 1 new commit, as a merge commit.
#> • 2f83eef Feature edit
#> Merge has resulted in merge conflict(s).
#> ✖ Git found conflicts in 1 file. Nothing was resolved for you.
#> ✖ README.md
#> ℹ Pick which version to keep, one clash at a time: `git.resolve()`.
#>   (`git.conflict_view()` shows them side by side first.)
#> ℹ Or open each file, look for `<<<<<<<` markers, keep what you want and delete
#>   the marker lines, then `git.stage()` or `git.add()` it.
#> ℹ Finish the merge with `git.continue()`, or go back to how things were with
#>   `git.abort()`.
git.abort(confirm = FALSE, repo = repo) # ...and we change our mind
#> ✔ The merge was abandoned. Everything is back to how it was before you started.
```
