# GitHub and GitLab side by side

easygit gives GitHub and GitLab (including a company or university
GitLab) one vocabulary. You type the same command; easygit looks at the
project’s remote, works out which server it is, and speaks that server’s
language for you. This guide lists the places where the two differ, so
the differences are never a surprise.

## The same idea, two names

| Idea | GitHub calls it | GitLab calls it | easygit command |
|----|----|----|----|
| A project on the server | repository | project | [`git.project_new()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md), [`git.repo_new()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md) |
| Who owns it | user or organization | user or group (groups nest: `lab/team`) | `group =` |
| Ask for a branch to be merged | pull request | merge request | [`git.mr()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md), [`git.pr()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md) |
| Automated builds | Actions workflow runs | pipelines | `git.ci.*()` |
| Where the build is described | `.github/workflows/*.yml` | `.gitlab-ci.yml` | (your files) |
| Tracked tasks | issues | issues | [`git.issue()`](https://andrew-farrey.github.io/easygit/reference/git.issue.md) |
| Copy someone’s project | fork | fork | [`git.project_fork()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md) |
| Marking a version | tag | tag | [`git.tag()`](https://andrew-farrey.github.io/easygit/reference/git.tag.md) |
| Announcing a version | release | release | [`git.release()`](https://andrew-farrey.github.io/easygit/reference/git.release.md) |

[`git.pr()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md),
[`git.pr_new()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md),
[`git.pr_show()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md),
[`git.pr_comment()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md),
[`git.pr_ready()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md),
[`git.pr_draft()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md),
[`git.pr_merge()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md),
[`git.pr_close()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
and
[`git.pr_checkout()`](https://andrew-farrey.github.io/easygit/reference/git.fork_sync.md)
are the same commands as the `git.mr*()` ones, for people who think in
GitHub terms.
[`git.repo_new()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md),
[`git.repo_list()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md),
[`git.repo_fork()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md)
and
[`git.repo_delete()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md)
are the same as the `git.project_*()` ones.

## One command per task

Every row below works on both servers. Nothing in this table needs you
to say which server you mean: easygit reads it from the project’s
remote.

| You want to… | Run |
|----|----|
| Sign in | `git.auth("github.com")`, `git.auth("git.mycompany.com")` |
| See how this repository is set up | [`git.sitrep()`](https://andrew-farrey.github.io/easygit/reference/git.sitrep.md) |
| Create a project, connect it, push | `git.project_new("name", group = "lab", host = "git.mycompany.com", push = TRUE)` |
| Download a project | `git.clone("lab/name", host = "git.mycompany.com")` |
| Copy someone’s project, keep it current | `git.project_fork("lab/name", host = ...)`, then [`git.fork_sync()`](https://andrew-farrey.github.io/easygit/reference/git.fork_sync.md) |
| Find projects | `git.project_list(search = "analysis")` |
| Is my branch green? | [`git.ci.status()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md), [`git.ci.errors()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md), [`git.ci.logs()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md) |
| Ask for a merge | `git.mr_new("Add trend figure")` |
| Review someone’s request locally | `git.mr_checkout(12)` |
| Read a request’s discussion, and add to it | `git.mr_show(12)`, `git.mr_comment(12, "Rebased.")` |
| Mark a draft ready for review, or back into draft | `git.mr_ready(12)`, `git.mr_draft(12)` |
| Merge or close a request (by number or exact title) | `git.mr_merge(12)`, `git.mr_merge("Add figure")`, `git.mr_close(12)` |
| Track a task | `git.issue_new("Fix axis")`, [`git.issue()`](https://andrew-farrey.github.io/easygit/reference/git.issue.md), `git.issue_close(7)`, `git.issue_reopen(7)` |
| Read an issue and its comments | `git.issue_show(7)` |
| Change an issue’s title, labels or assignee | `git.issue_edit(7, add_labels = "bug", assignee = "grace")` |
| Announce a version | `git.tag_new("v1.0.0", push = TRUE)`, then `git.release_new("v1.0.0", notes = "...")` |
| Sign in with SSH instead of a token | `git.ssh_key_new("github.com")`, [`git.ssh_test()`](https://andrew-farrey.github.io/easygit/reference/git.ssh_key_new.md) |
| Tidy up branches on the server | `git.branch_delete_remote("old")`, `git.project_default_branch("main")`, `git.branch_rename("main", "master", server = TRUE)` |
| Open the web page | [`git.browse()`](https://andrew-farrey.github.io/easygit/reference/git.browse.md), `git.browse("issues")` |

The commands return tibbles, so they pipe:

``` r

git.mr() |> dplyr::filter(draft) |> dplyr::pull(title)
git.ci.history(n = 30) |> dplyr::count(status)
git.project_list(host = "github.com") |> dplyr::filter(visibility == "public")
```

## Where they genuinely differ

### Visibility

Both have **private** (only people you invite) and **public** (anyone).
**Internal**, meaning “anyone with an account on this server”, exists on
every GitLab server. On GitHub it exists only for organizations on
GitHub Enterprise. `git.project_new(visibility = "internal")` on a
personal GitHub account stops and says so.

### Groups, subgroups and organizations

GitLab projects live in a *namespace*: your user, a group, or a subgroup
of a group, written `lab/team`. GitHub has users and organizations, one
level deep. `group = "lab/team"` is looked up as a GitLab group path; on
GitHub give just the organization’s name.

|  | GitHub | GitLab | easygit |
|----|----|----|----|
| Top-level collection | organization | group | [`git.group_list()`](https://andrew-farrey.github.io/easygit/reference/git.group_new.md) lists yours on both |
| A collection inside another | none (the nearest idea is a nested *team*, which groups people, not repositories) | subgroup | `git.group_new("Field Team", parent = "lab")` |
| Create one from R | not on github.com (use the website) | yes, with the right role | [`git.group_new()`](https://andrew-farrey.github.io/easygit/reference/git.group_new.md) |
| Delete one from R | not on github.com (use the website) | yes, owners only | [`git.group_delete()`](https://andrew-farrey.github.io/easygit/reference/git.group_new.md) |

[`git.group_new()`](https://andrew-farrey.github.io/easygit/reference/git.group_new.md)
stops on GitHub and says so, and points to the website. On GitLab a
subgroup needs the Maintainer or Owner role in its parent, and creating
a top-level group is often limited to administrators, which the error
message mentions when the server refuses. Deleting a group deletes every
project and subgroup inside it, so
[`git.group_delete()`](https://andrew-farrey.github.io/easygit/reference/git.group_new.md)
asks twice and makes you type the group’s full path.

### Tokens

|  | GitHub | GitLab |
|----|----|----|
| Needed permissions | `repo` (and `workflow`, `read:org`) | `api` |
| To delete projects | also `delete_repo` | `api` (and being an owner) |
| Environment variable easygit reads | `GITHUB_PAT` for github.com | `GITLAB_PAT` for gitlab.com, `GITLAB_PAT_<HOST>` for any other GitLab |
| Where you make one | `https://github.com/settings/tokens` | your server’s *Preferences \> Access tokens* |

[`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
walks you through making each, checks the permissions afterwards, and
tells you what is missing. A GitHub token may also need *SSO
authorization* for your organization; the error message says when that
is the problem.

### Merge requests and pull requests

- **Drafts.** GitLab marks a draft by a `Draft:` prefix in the title;
  GitHub has a draft flag. `git.mr_new(draft = TRUE)` does the right
  thing on each.
- **Merged vs closed.** GitLab lists *merged* requests directly. GitHub
  treats a merged pull request as a closed one that has a merge date, so
  easygit pages through the closed list to find the merged ones.
- **Downloading one.** GitHub keeps request code under
  `refs/pull/<n>/head`; GitLab under `refs/merge-requests/<n>/head`.
  `git.mr_checkout(n)` fetches the right one and names the branch
  `pr-<n>` or `mr-<n>`.

### Issues

GitHub counts pull requests as a kind of issue;
[`git.issue()`](https://andrew-farrey.github.io/easygit/reference/git.issue.md)
filters them out so you get issues only. GitLab keeps them apart.

### Deleting a project

GitHub deletes immediately. A GitLab server may keep a deleted project
for a grace period first, depending on its settings. Either way
[`git.project_delete()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md)
asks twice and makes you type the project’s name.

### Forks

On both, a fork is your own copy that remembers where it came from.
[`git.sitrep()`](https://andrew-farrey.github.io/easygit/reference/git.sitrep.md)
reports it (`role` is `"fork"`, `fork_of` names the original) and
[`git.fork_sync()`](https://andrew-farrey.github.io/easygit/reference/git.fork_sync.md)
keeps it current. GitHub creates forks in the background, so a fork can
take a few seconds to appear.

### Continuous integration

[`git.ci.status()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md)
and friends return the same columns for both. Provider details that have
no equivalent (for example GitLab’s pipeline `source`, or a GitHub run’s
`event`) stay available in each row’s `raw` column.

## What neither side can do from R

easygit works through each server’s public interface and a personal
access token, so a few things stay in the web page by design:

- creating an account, or a token (servers do not allow either from
  another token), which is why
  [`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
  opens the right page and guides you;
- approving a request someone else made, protecting branches, and other
  settings that need administrator rights;
- protecting branches, and removing protection that stops a branch being
  deleted (do these in the project’s settings).

[`vignette("happy-git-coverage")`](https://andrew-farrey.github.io/easygit/articles/happy-git-coverage.md)
lists these and other known limitations in full.
