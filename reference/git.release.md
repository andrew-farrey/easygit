# Releases on GitHub and GitLab

A *release* is a tag with a page on the server: a title, notes
describing what changed, and (on the website) downloadable files. People
watching the project are notified when you publish one. These commands
use one vocabulary for GitHub and GitLab. The tag itself is made by
[`git.tag_new()`](https://andrew-farrey.github.io/easygit/reference/git.tag.md).

## Usage

``` r
git.release(n = 20, repo = ".", remote = NULL)

git.release_show(tag, repo = ".", remote = NULL)

git.release_new(
  tag,
  title = NULL,
  notes = "",
  draft = FALSE,
  prerelease = FALSE,
  target = NULL,
  confirm = TRUE,
  repo = ".",
  remote = NULL
)

git.release_delete(
  tag,
  delete_tag = FALSE,
  confirm = TRUE,
  repo = ".",
  remote = NULL
)
```

## Arguments

- n:

  How many releases to list.

- repo:

  Path to the repository.

- remote:

  Remote name, or a project address such as
  `"https://git.mycompany.com/team/project"`.

- tag:

  The tag's name, for example `"v1.0.0"`.

- title:

  The release's title. Defaults to the tag name.

- notes:

  What changed. Markdown is fine.

- draft, prerelease:

  GitHub only: hold the release back as a draft, or mark it as not yet
  stable.

- target:

  The branch (or commit) to tag, when `tag` is not on the server yet.
  Leave `NULL` when you already pushed the tag.

- confirm:

  Set to `FALSE` to skip the confirmation question (scripts).

- delete_tag:

  Also delete the tag on the server. Anyone who relies on it loses it.

## Value

`git.release()` returns a tibble with `tag`, `title`, `draft`,
`prerelease`, `author`, `created`, `url`, `notes`, and the provider's
full record in `raw`. `git.release_show()` returns the release's files
as a tibble (`name`, `size`, `url`), with the release itself in its
`release` attribute. The others invisibly return the affected release as
a one-row tibble.

## Details

- `git.release()` lists them, newest first.

- `git.release_show()` reads one: its notes and the files attached to
  it.

- `git.release_new()` publishes one for a tag.

- `git.release_delete()` removes one. The tag stays unless you ask for
  it to go too.

Publishing and deleting notify or affect other people, so each asks for
confirmation (deleting the tag as well asks twice). In scripts they
refuse unless you pass `confirm = FALSE`. Listing and reading change
nothing.

The tag must be on the server. Either push it first
(`git.tag_new("v1.0.0", push = TRUE)`), or give `target`, the branch the
server should tag, and it creates the tag for you.

GitHub can hold a release back as a `draft` (visible only to people who
can write to the project) or mark it a `prerelease`. GitLab has neither,
and says so rather than quietly publishing.

## See also

Other saving work:
[`git.amend()`](https://andrew-farrey.github.io/easygit/reference/git.amend.md),
[`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md),
[`git.discard()`](https://andrew-farrey.github.io/easygit/reference/git.discard.md),
[`git.stash()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md),
[`git.tag()`](https://andrew-farrey.github.io/easygit/reference/git.tag.md)

## Examples

``` r
if (FALSE) { # \dontrun{
git.tag_new("v1.0.0", "First stable version", push = TRUE)
git.release_new("v1.0.0", notes = "First stable version.")
git.release()
git.release_show("v1.0.0")

# Let the server make the tag on main in one step
git.release_new("v1.1.0", target = "main", notes = "Adds the trend figure.")
} # }
```
