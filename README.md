# easygit

<!-- badges: start -->
[![R-CMD-check](https://github.com/andrew-farrey/easygit/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/andrew-farrey/easygit/actions/workflows/R-CMD-check.yaml)
[![Codecov test coverage](https://codecov.io/gh/andrew-farrey/easygit/branch/main/graph/badge.svg)](https://app.codecov.io/gh/andrew-farrey/easygit?branch=main)
[![pkgdown](https://github.com/andrew-farrey/easygit/actions/workflows/pkgdown.yaml/badge.svg)](https://andrew-farrey.github.io/easygit/)
[![Lifecycle: experimental](https://img.shields.io/badge/lifecycle-experimental-orange.svg)](https://lifecycle.r-lib.org/articles/stages.html#experimental)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](https://github.com/andrew-farrey/easygit/blob/main/LICENSE.md)
<!-- badges: end -->

**Version control from the R console. No terminal, no Git GUI.**

Documentation, guides and the full command reference:
<https://andrew-farrey.github.io/easygit/>

easygit gives routine Git (and GitHub / GitLab) a small, memorable vocabulary of
`git.` commands. They print readable output, return tibbles you can analyze,
and refuse to silently lose your work.

```r
library(easygit)

git.status()                          # what changed?
git.stage()                           # optional: choose the files to save (or git.add())
git.commit("Updated analysis")        # save a snapshot on your computer
git.push()                            # share it
git.pull()                            # get your collaborators' work
```

**Staging is optional.** Unlike Git itself, `git.commit()` stages everything that
changed for you, so `git.status()` then `git.commit("message")` is enough. Use
`git.stage()` (or `git.add()`) when you want to choose files first, as you would
by ticking the Staged boxes in the RStudio Git pane: once something is staged,
`git.commit()` saves only the staged files. Naming files, as in
`git.commit("message", files = "b.R")`, saves those files plus anything you had
already staged, and says which files came along. If you would rather `files`
mean exactly those files, add `files_only = TRUE`, or set
`options(easygit.files_only = TRUE)` once in your `.Rprofile`.

## Installation

easygit is not on CRAN yet, so install it from GitHub:

```r
# install.packages("pak")
pak::pak("andrew-farrey/easygit")
```

`remotes::install_github("andrew-farrey/easygit")` works too. A CRAN release is
planned; until then `install.packages("easygit")` will not find it.

easygit does its Git work through [gert](https://docs.ropensci.org/gert/) (version
2.4.0 or newer, which installs automatically) and its bundled libgit2 library. A
handful of features, such as showing staged changes and unstaging, call the `git`
program, and credential storage uses Git's credential helpers, so installing
[Git](https://git-scm.com/downloads/) is still recommended. easygit tells you
when a command needs it.

### Linux servers and Posit Workbench

On a Linux server, `gert` can fail to load because the system lacks the libgit2
it was built against (`libgit2.so.1.7: cannot open shared object file: No such
file or directory`), even though `install.packages("gert")` appeared to succeed.
easygit says so when it loads, and can fix it without an administrator:

```r
git.setup_libgit2()   # builds libgit2 into your own folder, once
```

It downloads a pinned, checked release, compiles it into R's per-user data
folder (or a `dir` you choose), and makes easygit load it from then on. It needs
`git`, `cmake`, `make`, a C compiler and the OpenSSL development files, and lists
anything missing first. See `vignette("workbench")`.

## A five-minute tour

```r
git.help()                            # the whole vocabulary on one screen
git.glossary("stash")                 # what does this Git word mean?

git.identity("Ada Lovelace", "ada@example.com")   # once per computer
git.auth()                            # guided sign-in to GitHub (no terminal)

git.clone("https://github.com/user/project.git")  # download a repository
git.status()
```

```
Repository: C:/work/project
Branch: main
↑ 1 local commit not pushed to origin/main yet. Run `git.push()`.

Changed, not staged:
  modified  analysis.R

New files (not tracked yet):
  new       figures/trend.png

Next: git.commit("describe what you did")
```

Every informational command returns a tibble when you assign it:

```r
st <- git.status()
st$file[st$status == "modified"]

git.history(n = 5)                    # commits; unpushed ones are flagged
git.diff()                            # line-by-line changes, with a tibble summary
```

### Practice safely

No GitHub account yet? `git.sandbox()` builds a throwaway repository (with a
local "remote" if you ask) so you can try every command without risk:

```r
repo <- git.sandbox(remote = TRUE)
writeLines("x <- 1", file.path(repo, "analysis.R"))
git.commit_push("Add analysis", repo = repo)
```

### Start from your institution's template

```r
options(easygit.template_source = "git.mycompany.com/group/templates")  # once
git.template()                        # list the templates
git.template_new("base", "my-project")  # download, rename, make the first commit
```

See `vignette("templates")`.

## The vocabulary

| You want to...                       | Run                                   |
|--------------------------------------|---------------------------------------|
| See what changed                     | `git.status()`, `git.diff()`          |
| Browse past work                     | `git.history()`                       |
| Save a snapshot                      | `git.commit("message")`               |
| Choose what goes in the next commit  | `git.stage("file")` or `git.add("file")`, `git.unstage("file")` |
| Save and share in one step           | `git.commit_push("message")`          |
| Share / receive                      | `git.push()`, `git.pull()`, `git.fetch()` |
| Work on an idea separately           | `git.branch_new("idea")`, `git.switch("main")` |
| Combine work                         | `git.merge("idea")`, `git.update()`, `git.rebase()` |
| Settle a conflicted merge            | `git.resolve()`, `git.conflict_view()` |
| Finish / abandon a conflicted merge  | `git.continue()`, `git.abort()`       |
| Take something back                  | `git.undo()`, `git.revert()`, `git.reset()` |
| Create a project on GitHub / GitLab  | `git.project_new(push = TRUE)`        |
| Fix up the last commit               | `git.amend()`                         |
| Mark a version                       | `git.tag_new("v1.0")`                 |
| How is this set up? Mine or theirs?  | `git.sitrep()`                        |
| Keep a fork current                  | `git.fork_sync()`                     |
| Sign in with an SSH key              | `git.ssh_key_new()`, `git.ssh_test()` |
| Clean up branches on the server      | `git.branch_delete_remote()`          |
| Track a task                         | `git.issue_new("title")`, `git.issue_show(7)`, `git.issue_edit(7, add_labels = "bug")` |
| Set unfinished work aside            | `git.stash()`, `git.stash_list()`, `git.stash_pop()`, `git.stash_drop()` |
| Throw away edits (asks first)        | `git.discard()`                       |
| Get an old version of a file back    | `git.restore("file", from = "HEAD~2")` |
| Sign in                              | `git.auth()`, `git.auth_status()`     |
| Check CI / why it failed             | `git.ci.status()`, `git.ci.errors()`  |
| Open / merge a merge request         | `git.mr_new("title")`, `git.mr_ready("title")`, `git.mr_merge("title")` |
| Read and join its discussion         | `git.mr_show(12)`, `git.mr_comment(12, "text")` |
| Announce a version                   | `git.tag_new("v1.0", push = TRUE)`, `git.release_new("v1.0")` |
| Start or download a repository       | `git.init()`, `git.clone("url")`      |
| Start from your institution's template | `git.template()`, `git.template_new("base", "name")` |

Everything is discoverable from the console: type `git.` and press Tab.

## Safety

- **Commits stay local until you push**, and every message says which is which.
- **Secrets are protected.** `.Renviron`, `.env`, `.Rhistory`, private keys and
  anything named like a token are never added automatically, even inside new
  folders.
- **Destructive actions ask first.** Discarding edits, deleting branches with
  unmerged work, force-pushing and rewriting history all show you what will be
  lost; the truly dangerous ones ask twice. In scripts they refuse to run
  unless you pass `confirm = FALSE` on purpose.
- **Nothing is resolved behind your back.** `git.pull()` only fast-forwards
  by itself; if you and the remote both moved on, `git.push()` and `git.pull()`
  show both sides and ask whether to merge or rebase. Conflicts are listed,
  never guessed at, and `git.undo()` takes back the last commit, pull, merge or
  rebase.
- **Credentials never touch your project.** Tokens go to your operating
  system's credential manager and are never printed.

## GitLab, GitHub and CI/CD

easygit reads the project's remote and works out whether it is **GitLab**
(gitlab.com or your organization's server) or **GitHub**, so the same commands
work on either. If a project has remotes on both, it asks which to use.

```r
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

```
✖ Pipeline 4812 FAILED on feature/trend (a1b2c3d) 4 min ago
  Jobs: 3 success, 1 failed, 1 skipped
  ✖ unit-tests (test)
  Why? git.ci.errors()   Full log: git.ci.logs()
```

See `vignette("gitlab-ci")`.

## Authentication

```r
git.auth_check()                # what is set up? changes nothing
git.auth()                      # checks, then fixes only what is missing
git.auth("gitlab.com")          # GitLab
git.auth("git.mycompany.com")   # enterprise / self-hosted
git.auth_status()               # what is connected, and does it still work?
```

`git.auth(keep = "renviron")` saves the token in your `~/.Renviron` instead (useful
on servers with no credential store). It stays there until you overwrite or delete
the line, and the file is plain text. For CI and scheduled jobs, set the
environment variable directly. See `vignette("authentication")`.

## Loading from `.Rprofile`

easygit prints a short message when it loads, including where you are if the
working directory is a repository, so a startup file is never silent. Silence
it with `options(easygit.quiet = TRUE)`.

## Learn more

- [The documentation site](https://andrew-farrey.github.io/easygit/): guides, the command reference and the changelog
- `vignette("easygit")`: a beginner's guide
- `vignette("workflow")`: a typical workflow, start to finish
- `vignette("templates")`: start a project from your institution's template
- `vignette("workbench")`: Posit Workbench and other Linux servers, including libgit2
- `vignette("collaboration")`: branches, merging and conflicts
- `vignette("authentication")`: signing in to GitHub, GitLab and enterprise hosts
- `vignette("undo")`: taking back a commit, a pull, a merge or a push
- `vignette("github-gitlab")`: the same commands on both, and where they differ
- `vignette("happy-git-coverage")`: what easygit covers from *Happy Git with R*, and the known limitations
- `vignette("gitlab-ci")`: GitLab, merge requests and CI/CD
- `vignette("safety")`: how easygit protects your work

## Getting help and contributing

- Questions and bug reports: [open an issue](https://github.com/andrew-farrey/easygit/issues/new/choose).
  Please never paste a token or password; see [SUPPORT.md](https://github.com/andrew-farrey/easygit/blob/main/.github/SUPPORT.md).
- Contributions are welcome. Read the [contributing guide](https://github.com/andrew-farrey/easygit/blob/main/.github/CONTRIBUTING.md) first.
- Security problems: report them privately, as described in the [security policy](https://github.com/andrew-farrey/easygit/blob/main/.github/SECURITY.md).

This project is released with a
[Contributor Code of Conduct](https://github.com/andrew-farrey/easygit/blob/main/.github/CODE_OF_CONDUCT.md).
By participating you agree to abide by its terms.

## Citation

Run `citation("easygit")` in R, or use the [CITATION.cff](https://github.com/andrew-farrey/easygit/blob/main/CITATION.cff)
file (GitHub's "Cite this repository" button reads it).

## AI development disclosure

I used Sonnet 5.5, Opus 5.5, and GPT-6.3 Astra to help develop easygit.
I have independently tested and verified most of the package's behavior
and am continuing to test the remaining functionality.

## License

MIT License. Copyright (c) 2026 University of Kentucky. See [LICENSE.md](https://github.com/andrew-farrey/easygit/blob/main/LICENSE.md).
