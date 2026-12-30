# What the Git words mean

`git.glossary()` explains the words Git and easygit use, in plain
language, without leaving R. Run it with no arguments for every word, or
pass a word (or part of one) to look it up. Each entry says what the
word means and which easygit command to reach for.

## Usage

``` r
git.glossary(term = NULL)
```

## Arguments

- term:

  Optional word to look up, for example `"stash"`, `"HEAD"` or
  `"upstream"`. Matches part of a word and ignores capital letters. It
  also matches words inside the explanations, so `"server"` finds every
  entry that mentions one.

## Value

A tibble with columns `term`, `meaning` and `command`, invisibly.

## Details

Every help page in easygit explains the words it uses. This page
collects them in one place for when you meet a word you do not know,
such as in a message on the console.

## See also

Other information:
[`git.diff()`](https://andrew-farrey.github.io/easygit/reference/git.diff.md),
[`git.help()`](https://andrew-farrey.github.io/easygit/reference/git.help.md),
[`git.history()`](https://andrew-farrey.github.io/easygit/reference/git.history.md),
[`git.status()`](https://andrew-farrey.github.io/easygit/reference/git.status.md)

## Examples

``` r
git.glossary("stash")
#> stash
#>   A shelf for unfinished work. Stashing saves your uncommitted edits there
#>   and puts your files back to the last commit. The edits are kept, not
#>   deleted, until you ask for them back. Handy before a pull.
#>   Try: `git.stash()`
#> 
#> pop (stash pop)
#>   Take the newest stash off the shelf and put its edits back into your
#>   files. Once restored, that stash is gone from the shelf.
#>   Try: `git.stash_pop()`
#> 
#> drop (stash drop)
#>   Throw a stash away without restoring it. The shelved edits are lost for
#>   good, so easygit asks first.
#>   Try: `git.stash_drop()`
#> 
#> discard
#>   Throw away your uncommitted edits and put files back the way they were at
#>   the last commit. Unlike a stash, nothing is kept, and it cannot be
#>   undone.
#>   Try: `git.discard()`
#> 
git.glossary("HEAD")
#> HEAD
#>   The commit you are on right now, the latest one on your current branch.
#>   HEAD~1 means one commit before it, HEAD~2 means two before it, and so on.
#>   These are how you point at the recent past.
#>   Try: `git.history()`
#> 
#> ahead / behind
#>   How your branch compares with the server's copy. Ahead means you have
#>   commits the server lacks, so you should push. Behind means the server has
#>   commits you lack, so you should pull. Both means you have each moved on.
#>   Try: `git.status()`
#> 
git.glossary()
#> repository
#>   A project folder that Git keeps the full history of. Often shortened to
#>   "repo". Every easygit command works on the repository you are in, or on
#>   the one you name with `repo =`.
#>   Try: `git.init()`
#> 
#> working folder
#>   The files you can see and edit right now. Git compares them with your
#>   last commit to tell what you have changed.
#>   Try: `git.status()`
#> 
#> commit
#>   A saved snapshot of your project at one moment, with a message saying
#>   what changed. A commit lives on your computer only. Nothing is shared
#>   with anyone until you push.
#>   Try: `git.commit()`
#> 
#> stage / staged
#>   Choosing which edited files go into your next commit. A file you have
#>   staged is waiting in line. easygit stages for you when you commit, so you
#>   rarely need this by hand.
#>   Try: `git.stage()`
#> 
#> untracked file
#>   A brand-new file that Git has never been told about. It is not part of
#>   any commit until you add it.
#>   Try: `git.add()`
#> 
#> commit id (SHA)
#>   The long code of letters and numbers that names one commit, like 4d3a9f2.
#>   The first seven characters are enough. Copy one from your history when a
#>   command asks for a commit.
#>   Try: `git.history()`
#> 
#> push
#>   Upload your commits to the server (GitHub, GitLab or another host) so
#>   others can see them and so they are backed up.
#>   Try: `git.push()`
#> 
#> pull
#>   Download new commits from the server and bring them into your branch. It
#>   is fetch plus merge in one step.
#>   Try: `git.pull()`
#> 
#> fetch
#>   Look at what is new on the server without changing any of your files. It
#>   is a safe way to check before you pull.
#>   Try: `git.fetch()`
#> 
#> remote
#>   A copy of your repository that lives on a server. A repository can have
#>   several remotes. They are known by short names such as origin.
#>   Try: `git.remote()`
#> 
#> origin
#>   The usual name for your main remote: the server copy you cloned from or
#>   first connected to. It is only a name, so a project can use something
#>   else.
#>   Try: `git.remote()`
#> 
#> upstream
#>   Two related meanings. For a branch, its upstream is the server branch it
#>   follows, which is what push and pull use by default. For a fork, an
#>   upstream remote is the original project you forked from.
#>   Try: `git.upstream()`
#> 
#> ahead / behind
#>   How your branch compares with the server's copy. Ahead means you have
#>   commits the server lacks, so you should push. Behind means the server has
#>   commits you lack, so you should pull. Both means you have each moved on.
#>   Try: `git.status()`
#> 
#> branch
#>   A parallel line of work inside one repository. You can experiment on a
#>   branch without disturbing the main line, then merge it back when it is
#>   ready.
#>   Try: `git.branch()`
#> 
#> main
#>   The name of the primary branch in most new projects. Older projects often
#>   call it master. It is only a name.
#>   Try: `git.default_branch()`
#> 
#> HEAD
#>   The commit you are on right now, the latest one on your current branch.
#>   HEAD~1 means one commit before it, HEAD~2 means two before it, and so on.
#>   These are how you point at the recent past.
#>   Try: `git.history()`
#> 
#> merge
#>   Combine another branch's commits into the one you are on. If both changed
#>   the same lines, Git cannot choose and reports a conflict.
#>   Try: `git.merge()`
#> 
#> conflict
#>   Two sets of changes touched the same lines, and Git cannot tell which to
#>   keep. It stops and waits for you to choose. easygit lists the files and
#>   walks you through each one.
#>   Try: `git.resolve()`
#> 
#> fast-forward
#>   A merge that needs no new commit, because your branch has nothing the
#>   other branch lacks, so Git just moves it forward to catch up. It is the
#>   cleanest kind of update.
#>   Try: `git.merge()`
#> 
#> rebase
#>   Another way to combine branches. Instead of joining them with a merge
#>   commit, it lifts your commits and replays them on top of the newest work,
#>   which gives a straight history. It makes new copies of your commits, so
#>   only rebase commits you have not pushed.
#>   Try: `git.rebase()`
#> 
#> stash
#>   A shelf for unfinished work. Stashing saves your uncommitted edits there
#>   and puts your files back to the last commit. The edits are kept, not
#>   deleted, until you ask for them back. Handy before a pull.
#>   Try: `git.stash()`
#> 
#> pop (stash pop)
#>   Take the newest stash off the shelf and put its edits back into your
#>   files. Once restored, that stash is gone from the shelf.
#>   Try: `git.stash_pop()`
#> 
#> drop (stash drop)
#>   Throw a stash away without restoring it. The shelved edits are lost for
#>   good, so easygit asks first.
#>   Try: `git.stash_drop()`
#> 
#> discard
#>   Throw away your uncommitted edits and put files back the way they were at
#>   the last commit. Unlike a stash, nothing is kept, and it cannot be
#>   undone.
#>   Try: `git.discard()`
#> 
#> amend
#>   Fold new edits, or a better message, into your most recent commit instead
#>   of making another one. Only do this for commits you have not pushed.
#>   Try: `git.amend()`
#> 
#> undo
#>   Step your branch back one move. Git rarely loses anything, so most
#>   mistakes can be taken back.
#>   Try: `git.undo()`
#> 
#> revert
#>   Undo an earlier commit by adding a new commit that does the opposite.
#>   History stays intact, which makes it the safe choice for commits you have
#>   already pushed.
#>   Try: `git.revert()`
#> 
#> reset
#>   Move your branch back to an earlier commit. A soft reset keeps your
#>   edits, ready to commit again. A mixed reset keeps them but unstages them.
#>   A hard reset throws them away, so it asks twice.
#>   Try: `git.reset()`
#> 
#> reflog
#>   Git's diary of where your branch has been. If a commit seems lost, it is
#>   usually still listed here and can be recovered.
#>   Try: `git.reflog()`
#> 
#> tag
#>   A permanent, human-friendly name for one commit, such as v1.0.3 or
#>   submitted-to-journal. Unlike a branch, it never moves.
#>   Try: `git.tag_new()`
#> 
#> clone
#>   Download a full copy of a repository, with all its history, from a server
#>   to your computer.
#>   Try: `git.clone()`
#> 
#> fork
#>   Your own copy of someone else's project on the server. You can change it
#>   freely and ask the original authors to take your changes with a pull
#>   request.
#>   Try: `git.project_fork()`
#> 
#> pull request / merge request
#>   A request asking a team to review a branch and merge it. GitHub calls it
#>   a pull request. GitLab calls it a merge request. easygit uses one
#>   vocabulary for both.
#>   Try: `git.mr_new()`
#> 
#> issue
#>   A tracked task, bug report or question attached to a project on GitHub or
#>   GitLab.
#>   Try: `git.issue_new()`
#> 
#> pipeline / CI
#>   CI (continuous integration) means the server automatically runs your
#>   tests and checks every time you push. A pipeline is one such run, made of
#>   jobs.
#>   Try: `git.ci.status()`
#> 
#> job
#>   One step inside a pipeline, such as running the tests or building the
#>   documentation. Each job passes or fails on its own.
#>   Try: `git.ci.jobs()`
#> 
#> artifact
#>   A file a job produced and the server kept for you to download, such as a
#>   report or a built package.
#>   Try: `git.ci.artifacts()`
#> 
#> test report
#>   The list of each automated test and whether it passed. GitLab builds one
#>   from the JUnit result files (a standard XML format) that a job hands
#>   over.
#>   Try: `git.ci.tests()`
#> 
#> annotation
#>   On GitHub, a problem a job pinned to a particular line of a file, such as
#>   a failed test or a warning.
#>   Try: `git.ci.tests()`
#> 
#> child pipeline
#>   A pipeline that a job in another pipeline started. GitLab also calls it a
#>   downstream pipeline.
#>   Try: `git.ci.jobs()`
#> 
#> .gitignore
#>   A plain file listing the files Git should never track, such as temporary
#>   files, large data and anything private.
#>   Try: `git.ignore()`
#> 
#> token
#>   A password-like code that lets easygit act for you on GitHub or GitLab.
#>   Treat it like a password: easygit stores it in your system's credential
#>   manager and never prints it.
#>   Try: `git.auth()`
#> 
#> secret
#>   A password, access token or private key. Git remembers everything it
#>   saves, so a secret that is committed stays in the history even after you
#>   delete it, and once it is pushed anyone who can see the project can read
#>   it. easygit scans what you are about to commit and stops if it finds one.
#>   Keep real values in your .Renviron file and look them up with
#>   Sys.getenv().
#>   Try: `git.commit()`
#> 
#> SSH key
#>   A pair of files that let you sign in to a server without a token: a
#>   private key that stays on your computer and a public key you register
#>   with the server.
#>   Try: `git.ssh_key_new()`
#> 
```
