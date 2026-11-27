# The easygit vocabulary at a glance

`git.help()` prints every easygit command grouped by what you are trying
to do, so you can learn the whole vocabulary in one screen. Pass a
keyword to filter.

## Usage

``` r
git.help(topic = NULL)
```

## Arguments

- topic:

  Optional word to filter by, for example `"branch"` or `"push"`.

## Value

A tibble with columns `group`, `command` and `description`, invisibly.

## See also

Other information:
[`git.diff()`](https://andrew-farrey.github.io/easygit/reference/git.diff.md),
[`git.history()`](https://andrew-farrey.github.io/easygit/reference/git.history.md),
[`git.status()`](https://andrew-farrey.github.io/easygit/reference/git.status.md)

## Examples

``` r
git.help()
#> Look around
#>   git.status()                                               What changed? Branch, unpushed commits, files
#>   git.diff()                                                 Line-by-line changes (what = all/staged/unstaged)
#>   git.history()                                              Recent commits; flags ones not pushed yet
#>   git.help()                                                 Print this list (git.help("branch") filters it)
#> 
#> Save your work
#>   git.commit("message")                                      Save a snapshot on your computer
#>   git.commit_push("message")                                 Save and share in one step
#>   git.add() / git.unstage()                                  Choose exactly which files to commit
#>   git.discard()                                              Throw away uncommitted edits (asks first)
#>   git.stash() / git.stash_pop()                              Shelve unfinished work, bring it back
#>   git.stash_list() / git.stash_drop()                        See or delete what is on the shelf
#> 
#> Undo
#>   git.undo()                                                 Take back the last commit, pull, merge or rebase (asks first)
#>   git.revert()                                               Cancel out an already-pushed commit with a new one
#>   git.reset("HEAD~1")                                        Move the branch back to an earlier commit (hard mode asks twice)
#>   git.reflog()                                               Where your branch has been recently; find lost work
#> 
#> Share
#>   git.push()                                                 Upload your commits
#>   git.pull()                                                 Download and bring in new commits (merge = / rebase = when you diverged)
#>   git.fetch()                                                Check for new commits without changing files
#>   git.remote() / git.remote_add()                            See or connect GitHub/GitLab addresses
#> 
#> Branches
#>   git.branch()                                               List branches
#>   git.branch_new("name")                                     Start a branch
#>   git.switch("name")                                         Move to another branch
#>   git.merge("name")                                          Bring a branch into this one (ff = for fast-forward control)
#>   git.rebase()                                               Replay your commits on top of another branch
#>   git.conflicts()                                            List files with unresolved merge conflicts
#>   git.continue() / git.abort()                               Finish, or back out of, a merge or rebase that hit conflicts
#>   git.merge_abort()                                          Back out of a conflicted merge (git.abort() does the same)
#>   git.branch_delete("name")                                  Remove a branch (asks first)
#> 
#> CI/CD (GitLab CI, GitHub Actions)
#>   git.ci.status()                                            How is my branch's latest pipeline doing?
#>   git.ci.errors()                                            Why did it fail? Error lines from failed jobs
#>   git.ci.history()                                           Recent pipelines / workflow runs
#>   git.ci.jobs()                                              Jobs of one pipeline
#>   git.ci.logs()                                              Read a job's log
#>   git.ci.artifacts()                                         List or download build artifacts
#>   git.ci.run() / git.ci.retry()                              Start or retry a pipeline (asks first)
#>   git.ci.cancel()                                            Stop a running pipeline (asks first)
#> 
#> Merge / pull requests
#>   git.mr()                                                   List merge requests (GitLab) / pull requests (GitHub)
#>   git.mr_new("title")                                        Open one from your current branch (asks first)
#>   git.mr_merge(id) / git.mr_close(id)                        Merge or close one (asks first)
#>   git.pr() / git.pr_new() / git.pr_merge() / git.pr_close()  Same commands, GitHub names
#> 
#> Project on the server
#>   git.project()                                              Default branch, visibility, URL
#>   git.browse()                                               Open the project, pipelines or MRs in your browser
#>   git.remote_use() / git.provider()                          Choose a remote; declare a server GitLab or GitHub
#> 
#> Set up
#>   git.identity("Name", "email")                              Tell Git who you are (once)
#>   git.init() / git.clone("url")                              Start or download a repository
#>   git.sandbox()                                              A throwaway practice repository
#> 
#> Sign in
#>   git.auth()                                                 Guided sign-in to GitHub / GitLab / enterprise
#>   git.auth_check()                                           Checklist of what is set up (changes nothing)
#>   git.auth_status()                                          Check what is connected
#>   git.auth_remove()                                          Sign out
#> 
#> Details for any command: `?git.commit`. Guides: `vignette("easygit")`
git.help("branch")
#> Look around
#>   git.status()                  What changed? Branch, unpushed commits, files
#>   git.help()                    Print this list (git.help("branch") filters it)
#> 
#> Undo
#>   git.reset("HEAD~1")           Move the branch back to an earlier commit (hard mode asks twice)
#>   git.reflog()                  Where your branch has been recently; find lost work
#> 
#> Branches
#>   git.branch()                  List branches
#>   git.branch_new("name")        Start a branch
#>   git.switch("name")            Move to another branch
#>   git.merge("name")             Bring a branch into this one (ff = for fast-forward control)
#>   git.rebase()                  Replay your commits on top of another branch
#>   git.conflicts()               List files with unresolved merge conflicts
#>   git.continue() / git.abort()  Finish, or back out of, a merge or rebase that hit conflicts
#>   git.merge_abort()             Back out of a conflicted merge (git.abort() does the same)
#>   git.branch_delete("name")     Remove a branch (asks first)
#> 
#> CI/CD (GitLab CI, GitHub Actions)
#>   git.ci.status()               How is my branch's latest pipeline doing?
#> 
#> Merge / pull requests
#>   git.mr_new("title")           Open one from your current branch (asks first)
#> 
#> Project on the server
#>   git.project()                 Default branch, visibility, URL
#> 
#> Details for any command: `?git.commit`. Guides: `vignette("easygit")`
```
