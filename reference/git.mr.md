# Merge requests (GitLab) and pull requests (GitHub)

A *merge request* (GitLab) or *pull request* (GitHub) asks your team to
review a branch and merge it. These functions use one vocabulary for
both; `git.pr()` and friends are aliases for people who think in GitHub
terms.

## Usage

``` r
git.mr(
  state = c("opened", "merged", "closed", "all"),
  n = 20,
  repo = ".",
  remote = NULL
)

git.mr_new(
  title,
  description = "",
  target = NULL,
  source = NULL,
  draft = FALSE,
  confirm = TRUE,
  repo = ".",
  remote = NULL
)

git.mr_merge(
  id,
  squash = FALSE,
  delete_branch = FALSE,
  confirm = TRUE,
  repo = ".",
  remote = NULL
)

git.mr_close(id, confirm = TRUE, repo = ".", remote = NULL)

git.mr_ready(id, confirm = TRUE, repo = ".", remote = NULL)

git.pr(
  state = c("opened", "merged", "closed", "all"),
  n = 20,
  repo = ".",
  remote = NULL
)

git.pr_new(
  title,
  description = "",
  target = NULL,
  source = NULL,
  draft = FALSE,
  confirm = TRUE,
  repo = ".",
  remote = NULL
)

git.pr_merge(
  id,
  squash = FALSE,
  delete_branch = FALSE,
  confirm = TRUE,
  repo = ".",
  remote = NULL
)

git.pr_close(id, confirm = TRUE, repo = ".", remote = NULL)

git.pr_ready(id, confirm = TRUE, repo = ".", remote = NULL)
```

## Arguments

- state:

  Which to list: `"opened"` (default), `"merged"`, `"closed"` or
  `"all"`.

- n:

  How many to list.

- repo:

  Path to the repository.

- remote:

  Remote name, or a project address such as
  `"https://git.mycompany.com/team/project"`.

- title:

  Title of the new request.

- description:

  Longer text for the request. Markdown is fine.

- target:

  Branch to merge *into*. `NULL` uses the project's default branch.

- source:

  Branch to merge *from*. `NULL` uses the branch you are on.

- draft:

  Open the request as a draft (work in progress) that cannot be merged
  until you run `git.mr_ready()`.

- confirm:

  Set to `FALSE` to skip the confirmation question (scripts).

- id:

  The request number (GitLab's `!12` is `12`; GitHub's `#12` is `12`),
  or its exact title in quotes. See "Naming a request".

- squash:

  Combine the request's commits into one when merging.

- delete_branch:

  Delete the source branch on the server after merging.

## Value

`git.mr()` returns a tibble with `id`, `title`, `state`, `source`,
`target`, `author`, `draft`, `created`, `url` and the provider's full
record in `raw`. The others invisibly return the affected request as a
one-row tibble.

## Details

- `git.mr()` lists them.

- `git.mr_new()` opens one from your current branch. The branch must be
  pushed first.

- `git.mr_ready()` marks a draft as ready for review.

- `git.mr_merge()` merges one on the server.

- `git.mr_close()` closes one without merging.

Opening, marking ready, merging and closing affect other people (they
are notified, and a merge changes the target branch), so each asks for
confirmation. In scripts they refuse unless you pass `confirm = FALSE`.

## A request's life

1.  **Push a branch**, then open a request from it with `git.mr_new()`.
    Add `draft = TRUE` while the work is unfinished.

2.  **A draft** says "not ready for review yet". Colleagues can look at
    it and CI runs on it, but the server refuses to merge a draft, which
    keeps half-finished work from being merged by accident.

3.  **When it is ready**, run `git.mr_ready()`. (On GitLab this removes
    the `Draft:` prefix from the title; on GitHub it uses the "ready for
    review" action.) Skip this step if you never made it a draft.

4.  **Merge it** with `git.mr_merge()`, then
    [`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
    to bring the merged work into your own copy. Or close it with
    `git.mr_close()` if it is not wanted.

## Naming a request

Every command that acts on one request takes its number (`git.mr()`
shows them) or its exact title in quotes, so merging is a single call:
`git.mr_merge("Add trend figure")`. A title is matched against the open
requests, ignoring case and a leading `Draft:`. If nothing matches, or
more than one request has that title, easygit stops and says so rather
than guess, because a wrong guess here would merge or close the wrong
request.

## See also

Other CI/CD:
[`git.ci`](https://andrew-farrey.github.io/easygit/reference/git.ci.md),
[`git.ci.run()`](https://andrew-farrey.github.io/easygit/reference/git.ci.run.md),
[`git.issue()`](https://andrew-farrey.github.io/easygit/reference/git.issue.md)

## Examples

``` r
if (FALSE) { # \dontrun{
git.mr()
git.push()

# Open a request, merge it by its title, then bring the result home
git.mr_new("Add trend figure", description = "Closes the plotting task.")
git.mr_merge("Add trend figure")
git.pull()

# Or open it as a draft first, and mark it ready when it is
git.mr_new("Add trend figure", draft = TRUE)
git.mr_ready("Add trend figure")
git.mr_merge(12, squash = TRUE)   # by number, combining the commits
} # }
```
