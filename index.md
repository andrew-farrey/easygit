# easygit

**Version control from the R console. No terminal, no Git GUI.**

Documentation, guides and the full command reference:
<https://andrew-farrey.github.io/easygit/>

easygit gives routine Git (and GitHub / GitLab) a small, memorable
vocabulary of `git.` commands. They print readable output, return
tibbles you can analyze, and refuse to silently lose your work.

``` r

library(easygit)

git.status()                          # what changed?
git.stage()                           # optional: choose the files to save (or git.add())
git.commit("Updated analysis")        # save a snapshot on your computer
git.push()                            # share it
git.pull()                            # get your collaborators' work
```

**Staging is optional.** Unlike Git itself,
[`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
stages everything that changed for you, so
[`git.status()`](https://andrew-farrey.github.io/easygit/reference/git.status.md)
then `git.commit("message")` is enough. Use
[`git.stage()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
(or
[`git.add()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md))
when you want to choose files first, as you would by ticking the Staged
boxes in the RStudio Git pane: once something is staged,
[`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
saves only the staged files. Naming files, as in
`git.commit("message", files = "b.R")`, saves those files plus anything
you had already staged, and says which files came along. If you would
rather `files` mean exactly those files, add `files_only = TRUE`, or set
`options(easygit.files_only = TRUE)` once in your `.Rprofile`.

## Installation

easygit is not on CRAN yet, so install it from GitHub:

``` r

# install.packages("pak")
pak::pak("andrew-farrey/easygit")
```

`remotes::install_github("andrew-farrey/easygit")` works too. A CRAN
release is planned; until then `install.packages("easygit")` will not
find it.

easygit does its Git work through
[gert](https://docs.ropensci.org/gert/) (version 2.4.0 or newer, which
installs automatically) and its bundled libgit2 library. A handful of
features, such as showing staged changes and unstaging, call the `git`
program, and credential storage uses Git’s credential helpers, so
installing [Git](https://git-scm.com/downloads/) is still recommended.
easygit tells you when a command needs it.

### Linux Servers and Posit Workbench

On a Linux server, `gert` can fail to load because the system lacks the
libgit2 it was built against
(`libgit2.so.1.7: cannot open shared object file: No such file or directory`),
even though `install.packages("gert")` appeared to succeed. easygit says
so when it loads, and can fix it without an administrator:

``` r

git.setup_libgit2()   # builds libgit2 into your own folder, once
```

It downloads a pinned, checked release, compiles it into R’s per-user
data folder (or a `dir` you choose), and makes easygit load it from then
on. It needs `git`, `cmake`, `make`, a C compiler and the OpenSSL
development files, and lists anything missing first. See
[`vignette("workbench")`](https://andrew-farrey.github.io/easygit/articles/workbench.md).

## A Five-Minute Tour

``` r

git.help()                            # the whole vocabulary on one screen
git.glossary("stash")                 # what does this Git word mean?

git.identity("Ada Lovelace", "ada@example.com")   # once per computer
git.auth()                            # guided sign-in to GitHub (no terminal)

git.clone("https://github.com/user/project.git")  # download a repository
git.status()
```

    Repository: C:/work/project
    Branch: main
    ↑ 1 local commit not pushed to origin/main yet. Run `git.push()`.

    Changed, not staged:
      modified  analysis.R

    New files (not tracked yet):
      new       figures/trend.png

    Next: git.commit("describe what you did")

Every informational command returns a tibble when you assign it:

``` r

st <- git.status()
st$file[st$status == "modified"]

git.history(n = 5)                    # commits; unpushed ones are flagged
git.diff()                            # line-by-line changes, with a tibble summary
```

### Practice Safely

No GitHub account yet?
[`git.sandbox()`](https://andrew-farrey.github.io/easygit/reference/git.sandbox.md)
builds a throwaway repository (with a local “remote” if you ask) so you
can try every command without risk:

``` r

repo <- git.sandbox(remote = TRUE)
writeLines("x <- 1", file.path(repo, "analysis.R"))
git.commit_push("Add analysis", repo = repo)
```

### Start from Your Institution’s Template

``` r

options(easygit.template_source = "git.mycompany.com/group/templates")  # once
git.template()                        # list the templates
git.template_new("base", "my-project")  # download, rename, make the first commit
```

See
[`vignette("templates")`](https://andrew-farrey.github.io/easygit/articles/templates.md).

## The Vocabulary

| You want to… | Run |
|----|----|
| See what changed | [`git.status()`](https://andrew-farrey.github.io/easygit/reference/git.status.md), [`git.diff()`](https://andrew-farrey.github.io/easygit/reference/git.diff.md) |
| Browse past work | [`git.history()`](https://andrew-farrey.github.io/easygit/reference/git.history.md) |
| Save a snapshot | `git.commit("message")` |
| Choose what goes in the next commit | `git.stage("file")` or `git.add("file")`, `git.unstage("file")` |
| Save and share in one step | `git.commit_push("message")` |
| Share / receive | [`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md), [`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md), [`git.fetch()`](https://andrew-farrey.github.io/easygit/reference/git.push.md) |
| Work on an idea separately | `git.branch_new("idea")`, `git.switch("main")` |
| Combine work | `git.merge("idea")`, [`git.update()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md), [`git.rebase()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md) |
| Settle a conflicted merge | [`git.resolve()`](https://andrew-farrey.github.io/easygit/reference/git.resolve.md), [`git.conflict_view()`](https://andrew-farrey.github.io/easygit/reference/git.resolve.md) |
| Finish / abandon a conflicted merge | [`git.continue()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md), [`git.abort()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md) |
| Take something back | [`git.undo()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md), [`git.revert()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md), [`git.reset()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md) |
| Create a project on GitHub / GitLab | `git.project_new(push = TRUE)` |
| Fix up the last commit | [`git.amend()`](https://andrew-farrey.github.io/easygit/reference/git.amend.md) |
| Mark a version | `git.tag_new("v1.0")` |
| How is this set up? Mine or theirs? | [`git.sitrep()`](https://andrew-farrey.github.io/easygit/reference/git.sitrep.md) |
| Keep a fork current | [`git.fork_sync()`](https://andrew-farrey.github.io/easygit/reference/git.fork_sync.md) |
| Sign in with an SSH key | [`git.ssh_key_new()`](https://andrew-farrey.github.io/easygit/reference/git.ssh_key_new.md), [`git.ssh_test()`](https://andrew-farrey.github.io/easygit/reference/git.ssh_key_new.md) |
| Clean up branches on the server | [`git.branch_delete_remote()`](https://andrew-farrey.github.io/easygit/reference/git.branch_delete_remote.md) |
| Track a task | `git.issue_new("title")`, `git.issue_show(7)`, `git.issue_edit(7, add_labels = "bug")` |
| Set unfinished work aside | [`git.stash()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md), [`git.stash_list()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md), [`git.stash_pop()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md), [`git.stash_drop()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md) |
| Throw away edits (asks first) | [`git.discard()`](https://andrew-farrey.github.io/easygit/reference/git.discard.md) |
| Get an old version of a file back | `git.restore("file", from = "HEAD~2")` |
| Sign in | [`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md), [`git.auth_status()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md) |
| Check CI / why it failed | [`git.ci.status()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md), [`git.ci.errors()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md) |
| Open / merge a merge request | `git.mr_new("title")`, `git.mr_ready("title")`, `git.mr_merge("title")` |
| Read and join its discussion | `git.mr_show(12)`, `git.mr_comment(12, "text")` |
| Announce a version | `git.tag_new("v1.0", push = TRUE)`, `git.release_new("v1.0")` |
| Start or download a repository | [`git.init()`](https://andrew-farrey.github.io/easygit/reference/git.init.md), `git.clone("url")` |
| Start from your institution’s template | [`git.template()`](https://andrew-farrey.github.io/easygit/reference/git.template.md), `git.template_new("base", "name")` |

Everything is discoverable from the console: type `git.` and press Tab.

## Safety

- **Commits stay local until you push**, and every message says which is
  which.
- **Secrets are protected.** `.Renviron`, `.env`, `.Rhistory`, private
  keys and anything named like a token are never added automatically,
  even inside new folders.
- **Destructive actions ask first.** Discarding edits, deleting branches
  with unmerged work, force-pushing and rewriting history all show you
  what will be lost; the truly dangerous ones ask twice. In scripts they
  refuse to run unless you pass `confirm = FALSE` on purpose.
- **Nothing is resolved behind your back.**
  [`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
  only fast-forwards by itself; if you and the remote both moved on,
  [`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
  and
  [`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
  show both sides and ask whether to merge or rebase. Conflicts are
  listed, never guessed at, and
  [`git.undo()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
  takes back the last commit, pull, merge or rebase.
- **Credentials never touch your project.** Tokens go to your operating
  system’s credential manager and are never printed.

## GitLab, GitHub and CI/CD

easygit reads the project’s remote and works out whether it is
**GitLab** (gitlab.com or your organization’s server) or **GitHub**, so
the same commands work on either. If a project has remotes on both, it
asks which to use.

``` r

git.ci.status()      # is my branch green?
git.ci.errors()      # why not? error lines from every failed job
git.ci.logs()        # a job's log, cleaned up
git.ci.history()     # recent pipelines / runs, as a tibble
git.ci.jobs()        # jobs by stage, with durations
git.ci.artifacts()   # list or download build artifacts
git.ci.retry()       # re-run failed jobs (asks first)

git.mr()                          # merge requests (GitLab) / pull requests (GitHub)
git.mr_new("Add trend figure")    # open one from this branch (asks first)
git.mr_merge("Add trend figure")  # merge it by title or number (asks first)
```

    ✖ Pipeline 4812 FAILED on feature/trend (a1b2c3d) 4 min ago
      Jobs: 3 success, 1 failed, 1 skipped
      ✖ unit-tests (test)
      Why? git.ci.errors()   Full log: git.ci.logs()

See
[`vignette("gitlab-ci")`](https://andrew-farrey.github.io/easygit/articles/gitlab-ci.md).

## Authentication

``` r

git.auth_check()                # what is set up? changes nothing
git.auth()                      # checks, then fixes only what is missing
git.auth("gitlab.com")          # GitLab
git.auth("git.mycompany.com")   # enterprise / self-hosted
git.auth_status()               # what is connected, and does it still work?
```

`git.auth(keep = "renviron")` saves the token in your `~/.Renviron`
instead (useful on servers with no credential store). It stays there
until you overwrite or delete the line, and the file is plain text. For
CI and scheduled jobs, set the environment variable directly. See
[`vignette("authentication")`](https://andrew-farrey.github.io/easygit/articles/authentication.md).

## Loading from `.Rprofile`

easygit prints a short message when it loads, including where you are if
the working directory is a repository, so a startup file is never
silent. Silence it with `options(easygit.quiet = TRUE)`.

## Learn More

- [The documentation site](https://andrew-farrey.github.io/easygit/):
  guides, the command reference and the changelog
- [`vignette("easygit")`](https://andrew-farrey.github.io/easygit/articles/easygit.md):
  a beginner’s guide
- [`vignette("workflow")`](https://andrew-farrey.github.io/easygit/articles/workflow.md):
  a typical workflow, start to finish
- [`vignette("templates")`](https://andrew-farrey.github.io/easygit/articles/templates.md):
  start a project from your institution’s template
- [`vignette("workbench")`](https://andrew-farrey.github.io/easygit/articles/workbench.md):
  Posit Workbench and other Linux servers, including libgit2
- [`vignette("collaboration")`](https://andrew-farrey.github.io/easygit/articles/collaboration.md):
  branches, merging and conflicts
- [`vignette("authentication")`](https://andrew-farrey.github.io/easygit/articles/authentication.md):
  signing in to GitHub, GitLab and enterprise hosts
- [`vignette("undo")`](https://andrew-farrey.github.io/easygit/articles/undo.md):
  taking back a commit, a pull, a merge or a push
- [`vignette("github-gitlab")`](https://andrew-farrey.github.io/easygit/articles/github-gitlab.md):
  the same commands on both, and where they differ
- [`vignette("happy-git-coverage")`](https://andrew-farrey.github.io/easygit/articles/happy-git-coverage.md):
  what easygit covers from *Happy Git with R*, and the known limitations
- [`vignette("gitlab-ci")`](https://andrew-farrey.github.io/easygit/articles/gitlab-ci.md):
  GitLab, merge requests and CI/CD
- [`vignette("safety")`](https://andrew-farrey.github.io/easygit/articles/safety.md):
  how easygit protects your work

## Getting Help and Contributing

- Questions and bug reports: [open an
  issue](https://github.com/andrew-farrey/easygit/issues/new/choose).
  Please never paste a token or password; see
  [SUPPORT.md](https://github.com/andrew-farrey/easygit/blob/main/.github/SUPPORT.md).
- Contributions are welcome. Read the [contributing
  guide](https://github.com/andrew-farrey/easygit/blob/main/.github/CONTRIBUTING.md)
  first.
- Security problems: report them privately, as described in the
  [security
  policy](https://github.com/andrew-farrey/easygit/blob/main/.github/SECURITY.md).

This project is released with a [Contributor Code of
Conduct](https://github.com/andrew-farrey/easygit/blob/main/.github/CODE_OF_CONDUCT.md).
By participating you agree to abide by its terms.

## Citation

Run `citation("easygit")` in R, or use the
[CITATION.cff](https://github.com/andrew-farrey/easygit/blob/main/CITATION.cff)
file (GitHub’s “Cite this repository” button reads it).

## AI Development Disclosure

I used Sonnet 5.5, Opus 5.5, and GPT-6.3 Astra to help develop easygit.
I have independently tested and verified most of the package’s behavior
and am continuing to test the remaining functionality.

## License

MIT License. Copyright (c) 2026 University of Kentucky. See
[LICENSE.md](https://github.com/andrew-farrey/easygit/blob/main/LICENSE.md).
