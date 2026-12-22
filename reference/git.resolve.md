# Settle merge conflicts by choosing a side

When
[`git.merge()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md),
[`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
or
[`git.rebase()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md)
stops on a conflict, `git.resolve()` walks you through it. For every
spot where the two sides clash it shows both versions and asks what to
keep:

## Usage

``` r
git.resolve(
  keep = c("ask", "mine", "theirs", "both"),
  files = NULL,
  whole_file = FALSE,
  view = FALSE,
  continue = FALSE,
  confirm = TRUE,
  repo = "."
)

git.conflict_view(files = NULL, open = TRUE, repo = ".")
```

## Arguments

- keep:

  `"ask"` (the default) asks about each clash. `"mine"`, `"theirs"` or
  `"both"` settle every clash that way without asking.

- files:

  Which conflicted files to settle, as shown by
  [`git.conflicts()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md).
  `NULL` means all of them.

- whole_file:

  With `keep = "mine"` or `"theirs"`, take the entire file from that
  side, discarding the other side's changes to it as well as the
  clashes. easygit asks first.

- view:

  Open `git.conflict_view()` first, so you can read the clashes side by
  side in the Viewer pane while you answer.

- continue:

  Run
  [`git.continue()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md)
  straight away when every conflict is settled.

- confirm:

  Set to `FALSE` to skip the confirmation question that
  `whole_file = TRUE` asks (scripts).

- repo:

  Path to the repository.

- open:

  Show the page now. `FALSE` only writes it and returns its path.

## Value

`git.resolve()` invisibly returns a tibble with one row per file:
`file`, `action` (`"mine"`, `"theirs"`, `"both"`, `"mixed"`, `"typed"`,
`"edited"` or `"skipped"`) and `clashes` (how many clashing spots it
had). `git.conflict_view()` invisibly returns the path of the page it
wrote.

## Details

    -- conflict.txt: clash 1 of 2 (lines 4 to 8) --
      Mine (conflict-b):
        | version B
      Theirs (origin/main):
        | version A

      1: Keep mine
      2: Keep theirs
      3: Keep both (mine first)
      4: Type the text for this spot myself
      5: Edit the file myself (both versions are written into it)
      6: Skip this file for now

*Mine* always means your own work and *theirs* the work you are bringing
in, for a merge and for a rebase alike (Git itself swaps the two words
during a rebase; easygit does not).

Everything outside a clash is already combined and is left alone, so
keeping "mine" for a clash does **not** throw away the other side's
changes elsewhere in the file. To take a whole file from one side
instead, use `whole_file = TRUE`.

## Typing the text yourself

Choosing "Type the text for this spot myself" lets you write what the
spot should say without ever seeing a marker line. easygit asks for the
text at the console, one line at a time, and an empty line ends it.
Whatever you type replaces both versions at that spot, and only that
spot: the other clashes still get their own question. If you type
nothing, nothing changes and you are asked again.

## Editing by hand

Choosing "Edit the file myself" opens the file with both versions
written into it between three *marker lines*: one starting `<<<<<<<`, a
divider of `=======`, and one starting `>>>>>>>`. Keep the text you want
and delete everything else, markers included. If you make the two
versions read the same, easygit removes the markers for you; if any
marker lines are left otherwise, it tells you which line to look at.

## Seeing the clashes first

`git.conflict_view()` writes a read-only page that lays each clash out
side by side, mine on the left and theirs on the right, with a few lines
of context around it, and shows it in the RStudio Viewer pane (or your
web browser elsewhere). The clashes are numbered the way `git.resolve()`
numbers them, so you can read there and answer in the console. It
changes nothing. `git.resolve(view = TRUE)` opens it for you.

## Without questions

Give `keep` to settle every clash the same way, which also works in
scripts:

- `git.resolve("mine")` keeps your version of every clash.

- `git.resolve("theirs")` keeps the other side's.

- `git.resolve("both")` keeps both, yours first.

Name files in `files` to leave the others for later.

## Deleted files

When one side deleted a file that the other side changed, there are no
clashing lines to compare. `git.resolve()` asks whether to keep the file
or let it go (`"mine"` and `"theirs"` mean whichever side you pick,
deleted or not). Binary files are treated the same way: you pick a whole
version.

## Finishing

Once every file is settled, `git.resolve()` stages them and says so.
Finish with
[`git.continue()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md)
(or pass `continue = TRUE`), or go back to how things were with
[`git.abort()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md).

## See also

[`git.conflicts()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md)
to list the files,
[`git.continue()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md)
and
[`git.abort()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md)
to finish or abandon.

Other branching:
[`git.branch()`](https://andrew-farrey.github.io/easygit/reference/git.branch.md),
[`git.branch_delete_remote()`](https://andrew-farrey.github.io/easygit/reference/git.branch_delete_remote.md),
[`git.cherry()`](https://andrew-farrey.github.io/easygit/reference/git.cherry.md),
[`git.continue()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md),
[`git.merge()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md)

## Examples

``` r
repo <- git.sandbox()
git.branch_new("feature", repo = repo)
#> ✔ Created and switched to feature.
writeLines("feature version", file.path(repo, "README.md"))
git.commit("Feature edit", repo = repo)
#> ✔ Committed 6c0e819 on your computer: Feature edit (1 file)
#> ℹ This repository has no remote yet, so it only exists on this computer.
git.switch("main", repo = repo)
#> ✔ Switched to main.
writeLines("main version", file.path(repo, "README.md"))
git.commit("Main edit", repo = repo)
#> ✔ Committed 8aea2f5 on your computer: Main edit (1 file)
#> ℹ This repository has no remote yet, so it only exists on this computer.
git.merge("feature", repo = repo) # stops on the conflict
#> ℹ Merging feature into main: 1 new commit, as a merge commit.
#> • 6c0e819 Feature edit
#> Merge has resulted in merge conflict(s).
#> ✖ Git found conflicts in 1 file. Nothing was resolved for you.
#> ✖ README.md
#> ℹ Pick which version to keep, one clash at a time: `git.resolve()`.
#>   (`git.conflict_view()` shows them side by side first.)
#> ℹ Or open each file, look for `<<<<<<<` markers, keep what you want and delete
#>   the marker lines, then `git.stage()` or `git.add()` it.
#> ℹ Finish the merge with `git.continue()`, or go back to how things were with
#>   `git.abort()`.
git.resolve("theirs", repo = repo) # keep the feature branch's line
#> ✔ README.md: 1 clash settled (theirs).
#> ✔ Settled 1 file and staged it.
#> ℹ Every conflict is settled. Run `git.continue()` to finish, or `git.abort()` to go back.
git.continue(repo = repo)
#> ✔ Merge finished.
```
