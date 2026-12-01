# Issues on GitHub and GitLab

An *issue* is a tracked task, bug or question attached to a project.
These commands use one vocabulary for GitHub and GitLab.

## Usage

``` r
git.issue(
  state = c("opened", "closed", "all"),
  n = 20,
  repo = ".",
  remote = NULL
)

git.issue_show(id, system = FALSE, repo = ".", remote = NULL)

git.issue_new(
  title,
  description = "",
  labels = NULL,
  confirm = TRUE,
  repo = ".",
  remote = NULL
)

git.issue_comment(id, body, confirm = TRUE, repo = ".", remote = NULL)

git.issue_close(id, confirm = TRUE, repo = ".", remote = NULL)

git.issue_reopen(id, confirm = TRUE, repo = ".", remote = NULL)

git.issue_edit(
  id,
  title = NULL,
  description = NULL,
  labels = NULL,
  add_labels = NULL,
  remove_labels = NULL,
  assignee = NULL,
  confirm = TRUE,
  repo = ".",
  remote = NULL
)
```

## Arguments

- state:

  Which to list: `"opened"` (default), `"closed"` or `"all"`.

- n:

  How many to list.

- repo:

  Path to the repository.

- remote:

  Remote name, or a project address such as
  `"https://git.mycompany.com/team/project"`.

- id:

  The issue number: GitLab's `#12` and GitHub's `#12` are both `12`.

- system:

  For `git.issue_show()` on GitLab: also include the server's automatic
  notes ("closed", "changed the description", "added the label"). The
  default shows only what people wrote.

- title:

  Title of the new issue.

- description:

  Longer text. Markdown is fine.

- labels:

  Character vector of labels to attach. GitHub and GitLab both create
  labels that do not exist yet. For `git.issue_edit()` this is the
  complete new set.

- confirm:

  Set to `FALSE` to skip the confirmation question (scripts).

- body:

  The comment's text. Markdown is fine.

- add_labels, remove_labels:

  Labels to add or take off, leaving the rest as they are.

- assignee:

  For `git.issue_edit()`, the username (not the display name) to assign
  the issue to. `""` removes the assignee.

## Value

`git.issue()` returns a tibble with `id`, `title`, `state`, `author`,
`assignee`, `labels`, `comments` (how many), `created`, `url`, and the
provider's full record in `raw`. `git.issue_show()` returns the
conversation as a tibble with one row per entry: the opening description
first (`kind` is `"description"`), then each comment (`"comment"`), with
`author`, `created` and `body`. The issue's own details are in its
`issue` attribute. The others invisibly return the affected issue as a
one-row tibble.

## Details

- `git.issue()` lists them, with how many comments each has.

- `git.issue_show()` reads one: its description and every comment, in
  order.

- `git.issue_new()` opens one.

- `git.issue_comment()` adds a comment to one.

- `git.issue_close()` closes one, and `git.issue_reopen()` opens it
  again.

- `git.issue_edit()` changes its title, description, labels or assignee.

Opening, commenting, editing, closing and reopening notify other people,
so each asks for confirmation. In scripts they refuse unless you pass
`confirm = FALSE`. Listing and reading change nothing.

GitHub counts pull requests as a kind of issue; `git.issue()` leaves
them out, since
[`git.mr()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
/
[`git.pr()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
lists them.

## See also

Other CI/CD:
[`git.ci`](https://andrew-farrey.github.io/easygit/reference/git.ci.md),
[`git.ci.run()`](https://andrew-farrey.github.io/easygit/reference/git.ci.run.md),
[`git.mr()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)

## Examples

``` r
if (FALSE) { # \dontrun{
git.issue()                 # the list, with comment counts
git.issue_show(7)           # read issue 7: description and every comment
git.issue_new("Plot axis is mislabelled", labels = "bug")
git.issue_comment(7, "Fixed in the latest push.")
git.issue_close(7)
git.issue_reopen(7)         # it came back

# Change an existing issue
git.issue_edit(7, add_labels = "urgent", assignee = "grace")
git.issue_edit(7, title = "Plot axis labels overlap", remove_labels = "plots")

# The conversation is a tibble, so it can be filtered like any other
thread <- git.issue_show(7)
thread[thread$author == "ada", ]
} # }
```
