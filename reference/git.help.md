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
[`git.glossary()`](https://andrew-farrey.github.io/easygit/reference/git.glossary.md),
[`git.history()`](https://andrew-farrey.github.io/easygit/reference/git.history.md),
[`git.status()`](https://andrew-farrey.github.io/easygit/reference/git.status.md)

## Examples

``` r
git.help()
#> Look around
#>   git.status()                                                                                                                    What changed? Branch, unpushed commits, files
#>   git.glossary("word")                                                                                                            What does this Git word mean? Plain-language definitions
#>   git.diff()                                                                                                                      Line-by-line changes (what = all/staged/unstaged)
#>   git.history()                                                                                                                   Recent commits; flags ones not pushed yet
#>   git.parents()                                                                                                                   Compare a commit with each numbered parent
#>   git.help()                                                                                                                      Print this list (git.help("branch") filters it)
#> 
#> Save your work
#>   git.commit("message")                                                                                                           Save a snapshot on your computer
#>   git.commit_push("message")                                                                                                      Save and share in one step
#>   git.stage() / git.add() / git.unstage()                                                                                         Choose exactly which files to commit (git.add() is git.stage() by Git's name)
#>   git.discard()                                                                                                                   Throw away uncommitted edits (asks first)
#>   git.stash() / git.stash_pop()                                                                                                   Shelve your edits (kept, not deleted); pop puts them back
#>   git.stash_list() / git.stash_drop()                                                                                             See what is on the shelf; drop throws a stash away for good
#>   git.amend()                                                                                                                     Fold new edits into your last unpushed commit
#>   git.restore("file", from = "HEAD~2")                                                                                            Bring back a file as it was in an earlier commit
#>   git.tag() / git.tag_new("v1.0") / git.tag_delete()                                                                              Name a moment in history (release, submission)
#>   git.release() / git.release_show("v1.0") / git.release_new("v1.0") / git.release_delete()                                       List, read, publish or delete a release page for a tag (GitHub and GitLab; asks first)
#>   git.ignore("pattern")                                                                                                           Add to .gitignore (global = TRUE for all projects)
#> 
#> Undo
#>   git.undo()                                                                                                                      Take back the last commit, pull, merge or rebase (asks first)
#>   git.revert()                                                                                                                    Cancel out an already-pushed commit with a new one
#>   git.reset("HEAD~1")                                                                                                             Move the branch back to an earlier commit (hard mode asks twice)
#>   git.reflog()                                                                                                                    Where your branch has been recently; find lost work
#> 
#> Share
#>   git.push()                                                                                                                      Upload your commits
#>   git.pull()                                                                                                                      Download and bring in new commits (merge = / rebase = when you diverged)
#>   git.fetch()                                                                                                                     Check for new commits without changing files
#>   git.remote() / git.remote_add()                                                                                                 See or connect GitHub/GitLab addresses
#>   git.remote_rename() / git.remote_set_url() / git.remote_remove()                                                                Tidy your remotes
#>   git.remote_protocol("origin", "ssh")                                                                                            Switch a remote between HTTPS and SSH
#>   git.upstream()                                                                                                                  Which remote branch does each branch follow? (set with to =)
#>   git.fork_sync()                                                                                                                 Bring the original project's new commits into your fork
#> 
#> Branches
#>   git.branch()                                                                                                                    List branches
#>   git.branch_new("name")                                                                                                          Start a branch
#>   git.switch("name")                                                                                                              Move to another branch
#>   git.cherry("main")                                                                                                              Compare this branch's patches with main
#>   git.cherry_pick("id")                                                                                                           Copy commits or ranges onto this branch
#>   git.cherry_skip()                                                                                                               Skip a paused commit and continue on this branch
#>   git.merge("name")                                                                                                               Bring a branch into this one (ff = for fast-forward control)
#>   git.update()                                                                                                                    Catch this branch up with the server's main branch
#>   git.rebase()                                                                                                                    Replay your commits on top of another branch
#>   git.conflicts()                                                                                                                 List files with unresolved merge conflicts
#>   git.resolve()                                                                                                                   Settle a merge conflict: pick mine, theirs, both or type it at each clash
#>   git.conflict_view()                                                                                                             See each merge conflict side by side in the Viewer pane
#>   git.continue() / git.abort()                                                                                                    Finish, or back out of, a merge or rebase that hit conflicts
#>   git.merge_abort()                                                                                                               Back out of a conflicted merge (git.abort() does the same)
#>   git.branch_delete("name")                                                                                                       Remove a branch (asks first)
#>   git.branch_rename()                                                                                                             Rename a branch (server = TRUE renames it on GitHub/GitLab too)
#>   git.branch_delete_remote("name")                                                                                                Delete a branch from the server (asks first)
#> 
#> CI/CD (GitLab CI, GitHub Actions)
#>   git.ci.status()                                                                                                                 How is my branch's latest pipeline doing?
#>   git.ci.errors()                                                                                                                 Why did it fail? Error lines from failed jobs
#>   git.ci.history()                                                                                                                Recent pipelines / workflow runs
#>   git.ci.jobs()                                                                                                                   Jobs of one pipeline
#>   git.ci.logs()                                                                                                                   Read a job's log
#>   git.ci.tests()                                                                                                                  Which tests failed
#>   git.ci.artifacts()                                                                                                              List or download build artifacts
#>   git.ci.run() / git.ci.retry()                                                                                                   Start or retry a pipeline (asks first)
#>   git.ci.cancel()                                                                                                                 Stop a running pipeline (asks first)
#> 
#> Merge / pull requests
#>   git.mr()                                                                                                                        List merge requests (GitLab) / pull requests (GitHub)
#>   git.mr_new("title")                                                                                                             Open one from your current branch (asks first)
#>   git.mr_show(id)                                                                                                                 Read one request: its description and the whole discussion
#>   git.mr_comment(id, "text")                                                                                                      Add a comment to a request (asks first)
#>   git.mr_ready(id) / git.mr_draft(id)                                                                                             Mark a draft ready for review, or put a request back into draft (asks first)
#>   git.mr_merge(id) / git.mr_close(id)                                                                                             Merge or close one, by number or exact title (asks first)
#>   git.pr() / git.pr_new() / git.pr_show() / git.pr_comment() / git.pr_ready() / git.pr_draft() / git.pr_merge() / git.pr_close()  Same commands, GitHub names
#>   git.mr_checkout(id) / git.pr_checkout(id)                                                                                       Download a request's code as a local branch to review
#> 
#> Project on the server
#>   git.project()                                                                                                                   Default branch, visibility, URL
#>   git.browse()                                                                                                                    Open the project, pipelines or MRs in your browser
#>   git.remote_use() / git.provider()                                                                                               Choose a remote; declare a server GitLab or GitHub
#>   git.project_new("name")                                                                                                         Create a project on GitLab/GitHub and connect it (asks first)
#>   git.project_list()                                                                                                              Projects you can reach (search = , group = )
#>   git.project_fork()                                                                                                              Copy a project into your own space (asks first)
#>   git.group_new("name", parent = ) / git.group_list() / git.group_delete()                                                        Create, list or delete GitLab groups and subgroups (asks first); on GitHub, list organizations
#>   git.project_delete()                                                                                                            Permanently delete a project (asks twice, type its name)
#>   git.repo_new() / git.repo_list() / git.repo_fork() / git.repo_delete()                                                          Same commands, GitHub names
#>   git.sitrep()                                                                                                                    Who am I, where do I push, is it mine/theirs/a fork? (tibble)
#>   git.project_default_branch("main")                                                                                              Show or change the project's default branch
#> 
#> Issues
#>   git.issue()                                                                                                                     List issues, with comment counts (GitLab and GitHub)
#>   git.issue_show(id)                                                                                                              Read one issue: its description and every comment
#>   git.issue_new("title")                                                                                                          Open an issue (asks first)
#>   git.issue_comment(id, "text") / git.issue_close(id) / git.issue_reopen(id)                                                      Comment on, close or reopen an issue (asks first)
#>   git.issue_edit(id, title = , labels = , assignee = )                                                                            Change an issue's title, description, labels or assignee (asks first)
#> 
#> Sign in
#>   git.ssh_key_new() / git.ssh_key_add() / git.ssh_test()                                                                          Create, register and test an SSH key
#>   git.auth()                                                                                                                      Guided sign-in to GitHub / GitLab / enterprise
#>   git.auth_check()                                                                                                                Checklist of what is set up (changes nothing)
#>   git.auth_status()                                                                                                               Check what is connected
#>   git.auth_remove()                                                                                                               Sign out
#> 
#> Set up
#>   git.default_branch("main")                                                                                                      Name the first branch of every new repository
#>   git.identity("Name", "email")                                                                                                   Tell Git who you are (once)
#>   git.init() / git.clone("url")                                                                                                   Start or download a repository
#>   git.template() / git.template_new("base", "name")                                                                               List your institution's templates; start a project from one
#>   git.setup_libgit2()                                                                                                             On a Linux server where gert will not load, build the library it needs in your own folder
#>   git.sandbox()                                                                                                                   A throwaway practice repository
#> 
#> Details for any command: `?git.commit`. Guides: `vignette("easygit")`. Not sure what a word means? `git.glossary("stash")`
git.help("branch")
#> Look around
#>   git.status()                               What changed? Branch, unpushed commits, files
#>   git.help()                                 Print this list (git.help("branch") filters it)
#> 
#> Undo
#>   git.reset("HEAD~1")                        Move the branch back to an earlier commit (hard mode asks twice)
#>   git.reflog()                               Where your branch has been recently; find lost work
#> 
#> Branches
#>   git.branch()                               List branches
#>   git.branch_new("name")                     Start a branch
#>   git.switch("name")                         Move to another branch
#>   git.cherry("main")                         Compare this branch's patches with main
#>   git.cherry_pick("id")                      Copy commits or ranges onto this branch
#>   git.cherry_skip()                          Skip a paused commit and continue on this branch
#>   git.merge("name")                          Bring a branch into this one (ff = for fast-forward control)
#>   git.update()                               Catch this branch up with the server's main branch
#>   git.rebase()                               Replay your commits on top of another branch
#>   git.conflicts()                            List files with unresolved merge conflicts
#>   git.resolve()                              Settle a merge conflict: pick mine, theirs, both or type it at each clash
#>   git.conflict_view()                        See each merge conflict side by side in the Viewer pane
#>   git.continue() / git.abort()               Finish, or back out of, a merge or rebase that hit conflicts
#>   git.merge_abort()                          Back out of a conflicted merge (git.abort() does the same)
#>   git.branch_delete("name")                  Remove a branch (asks first)
#>   git.branch_rename()                        Rename a branch (server = TRUE renames it on GitHub/GitLab too)
#>   git.branch_delete_remote("name")           Delete a branch from the server (asks first)
#> 
#> CI/CD (GitLab CI, GitHub Actions)
#>   git.ci.status()                            How is my branch's latest pipeline doing?
#> 
#> Merge / pull requests
#>   git.mr_new("title")                        Open one from your current branch (asks first)
#>   git.mr_checkout(id) / git.pr_checkout(id)  Download a request's code as a local branch to review
#> 
#> Project on the server
#>   git.project()                              Default branch, visibility, URL
#>   git.project_default_branch("main")         Show or change the project's default branch
#> 
#> Share
#>   git.upstream()                             Which remote branch does each branch follow? (set with to =)
#> 
#> Set up
#>   git.default_branch("main")                 Name the first branch of every new repository
#> 
#> Details for any command: `?git.commit`. Guides: `vignette("easygit")`. Not sure what a word means? `git.glossary("stash")`
```
