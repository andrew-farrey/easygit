# Finish or abandon a merge or rebase that stopped on conflicts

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
`git.pull(rebase = TRUE)`) and a revert
([`git.revert()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)).

**Fixing a conflict, step by step**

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
[`git.merge()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md)

## Examples

``` r
# Two branches that edit the same line
repo <- git.sandbox()
git.branch_new("feature", repo = repo)
#> ✔ Created and switched to feature.
writeLines("feature version", file.path(repo, "README.md"))
git.commit("Feature edit", repo = repo)
#> ✔ Committed 41852b7 on your computer: Feature edit (1 file)
#> ℹ This repository has no remote yet, so it only exists on this computer.
git.switch("main", repo = repo)
#> ✔ Switched to main.
writeLines("main version", file.path(repo, "README.md"))
git.commit("Main edit", repo = repo)
#> ✔ Committed ba52baf on your computer: Main edit (1 file)
#> ℹ This repository has no remote yet, so it only exists on this computer.
git.merge("feature", repo = repo) # stops on the conflict
#> ℹ Merging feature into main: 1 new commit, as a merge commit.
#> • 41852b7 Feature edit
#> Merge has resulted in merge conflict(s).
#> ✖ Git found conflicts in 1 file. Nothing was resolved for you.
#> ✖ README.md
#> ℹ Open each file, look for `<<<<<<<` markers, and keep the version you want
#>   (delete the marker lines).
#> ℹ Then run `git.add()` on each fixed file, and `git.continue()` to finish the
#>   merge.
#> ℹ Or go back to how things were with `git.abort()`.
git.abort(confirm = FALSE, repo = repo) # ...and we change our mind
#> ✔ The merge was abandoned. Everything is back to how it was before you started.
```
