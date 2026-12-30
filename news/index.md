# Changelog

## easygit (development version)

- New
  [`git.ci.tests()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md)
  lists test results: GitLab’s test report, or on GitHub the problems
  jobs pinned to lines of files.

- CI commands now include jobs from GitLab child pipelines, and on
  GitHub look at every workflow run for the latest commit, not only the
  newest one.
  [`git.ci.history()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md)
  can filter by `"skipped"` and `"manual"`. Artifact downloads are no
  longer cut off after 30 seconds.

- Fixed ways to lose work:

  - `git.branch_rename(server = TRUE)` could delete a teammate’s
    commits.
  - Running
    [`git.mr_checkout()`](https://andrew-farrey.github.io/easygit/reference/git.fork_sync.md)
    again discarded your commits on that branch.
  - [`git.mr_merge()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
    on GitHub now refuses if the branch changed after you were asked, as
    it already did on GitLab.
  - [`git.amend()`](https://andrew-farrey.github.io/easygit/reference/git.amend.md)
    could rewrite a pushed commit from a new branch.

- Fixed merge conflicts:
  [`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
  and
  [`git.unstage()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
  crashed R;
  [`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
  could save conflict markers; a conflicted squash merge could not be
  aborted;
  [`git.merge_abort()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md)
  claimed to abort a rebase; and `git.merge(ff = "never")` reported
  success when Git had refused.

- Also fixed:
  [`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
  and
  [`git.fetch()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
  ignored the `remote` you named;
  [`git.rebase()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md)
  did nothing on a branch that was only behind;
  [`git.undo()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
  refused right after
  [`git.reset()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md);
  [`git.tag()`](https://andrew-farrey.github.io/easygit/reference/git.tag.md)
  was not newest first;
  [`git.unstage()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
  and
  [`git.discard()`](https://andrew-farrey.github.io/easygit/reference/git.discard.md)
  ignored folder names;
  [`git.diff()`](https://andrew-farrey.github.io/easygit/reference/git.diff.md)
  and
  [`git.history()`](https://andrew-farrey.github.io/easygit/reference/git.history.md)
  missed paths given from a subfolder; and a commit now warns when its
  contents could not be scanned for secrets.

- Inspect parent numbers and changes with
  [`git.parents()`](https://andrew-farrey.github.io/easygit/reference/git.parents.md).
  Pick a single merge with `git.cherry_pick("id", mainline = 1)` after
  reviewing which parent should serve as the baseline.

- Compare patches with
  [`git.cherry()`](https://andrew-farrey.github.io/easygit/reference/git.cherry.md)
  and copy individual commits, ordered vectors or two-dot ranges with
  [`git.cherry_pick()`](https://andrew-farrey.github.io/easygit/reference/git.cherry.md).
  Review the full sequence before confirming. If Git pauses, use
  [`git.continue()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md),
  [`git.cherry_skip()`](https://andrew-farrey.github.io/easygit/reference/git.cherry.md)
  or
  [`git.abort()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md).

## easygit 0.1.0

First release.

- **[`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md),
  [`git.commit_push()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
  and
  [`git.amend()`](https://andrew-farrey.github.io/easygit/reference/git.amend.md)
  now read what you are about to save and stop if it contains a
  password, token or key.** Until now only file names were checked, and
  only for files easygit staged itself, so a token pasted into
  `analysis.R`, or a file you staged by hand, went straight into
  history. The scan looks at the staged lines for GitHub, GitLab, AWS,
  Slack, Stripe and Google keys, private keys, `password <- "..."` style
  assignments, `NAME=value` settings lines and passwords inside web
  addresses. It reports the file and line, never the secret. At the
  console you can answer yes to go ahead; in a script it stops.
  `allow_risky = TRUE` turns it off for one commit. Placeholders such as
  `"your-token-here"` and lookups such as `Sys.getenv("PAT")` are not
  flagged.

- **Safety fixes from a review of everything that can lose work.**

  - `git.push(force = TRUE)` now lists the commits on the server that
    the push would remove, with who made them, and refuses if anyone
    pushes to the branch before Git updates it (the protection Git calls
    `--force-with-lease`).
  - [`git.restore()`](https://andrew-farrey.github.io/easygit/reference/git.amend.md)
    given a folder or a pattern such as `"R/*.R"` now asks before it
    overwrites uncommitted edits, and lists the files. Before, it only
    asked when the name matched one changed file exactly.
  - [`git.branch_delete_remote()`](https://andrew-farrey.github.io/easygit/reference/git.branch_delete_remote.md)
    checks whether the branch has commits that are not in the default
    branch. It lists them, and asks twice when no local branch of yours
    holds them either. Git refuses to delete a branch that changed after
    the check. It no longer says “your own copy is untouched” when you
    have no copy.
  - On GitHub, `git.mr_merge(delete_branch = TRUE)` only deletes a
    branch in the same project. A pull request from a fork keeps its
    branch, so a branch of yours with the same name is never deleted by
    mistake. The question now says which branch will be deleted, and a
    refused delete is reported after the merge instead of looking like a
    failed merge.
  - The secret check no longer stops a commit that removes a file such
    as `.Renviron` from the project. Taking a secret out is always
    allowed.

- easygit now asks for rlang 1.2.0 or newer. It uses
  [`rlang::check_bool()`](https://rlang.r-lib.org/reference/check_type_scalar.html)
  and
  [`rlang::check_string()`](https://rlang.r-lib.org/reference/check_type_scalar.html),
  which rlang 1.1 does not export, so
  [`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
  failed with rlang 1.1.

- **[`git.glossary()`](https://andrew-farrey.github.io/easygit/reference/git.glossary.md)
  explains the Git words easygit uses, in plain language.** Run
  `git.glossary("stash")` to look one up, or
  [`git.glossary()`](https://andrew-farrey.github.io/easygit/reference/git.glossary.md)
  for all of them. The stash help page now says what stash, pop, drop
  and list each do, and what to use instead when you only want your
  edits gone
  ([`git.discard()`](https://andrew-farrey.github.io/easygit/reference/git.discard.md)).
  Messages that used `HEAD~2` or “fast-forward” now say what those mean,
  and
  [`git.stash_list()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md),
  [`git.stash_pop()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md)
  and
  [`git.stash_drop()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md)
  explain what happened to your edits.

- **[`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
  and
  [`git.commit_push()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
  now say when files you had staged earlier came along with the `files`
  you named, and `files_only = TRUE` makes `files` binding.** By default
  nothing changes about what is committed: staging is a promise, so
  staged files are included. The message lists them and points to the
  opt-out. With `files_only = TRUE`, or
  `options(easygit.files_only = TRUE)` for every session, easygit
  refuses before touching anything when a staged file is outside
  `files`, and names the files and the ways out. In either mode, a
  `files` selection that matches no changed file (a typo, say) no longer
  commits other staged work; it says that nothing matched. Naming a file
  that is already staged no longer warns that there was nothing to
  stage.

- Fixed: `git.history(file = )` could mark a commit as “local only” when
  it was already pushed, because it compared against a capped log of the
  whole branch. Each commit is now checked against the remote branch
  directly, and the answer is `NA`, not `FALSE`, when that check cannot
  be made.

- Fixed:
  [`git.default_branch()`](https://andrew-farrey.github.io/easygit/reference/git.remote_rename.md)
  and
  [`git.sitrep()`](https://andrew-farrey.github.io/easygit/reference/git.sitrep.md)
  returned `NA` right after `git.default_branch("trunk")` saved a name,
  because libgit2 lists the setting in lowercase.
  [`git.init()`](https://andrew-farrey.github.io/easygit/reference/git.init.md)
  now starts on the saved name (or `"main"` when none is saved), which
  is what
  [`git.default_branch()`](https://andrew-farrey.github.io/easygit/reference/git.remote_rename.md)
  has always said it does. An explicit `branch =` still wins, and the
  practice project from
  [`git.sandbox()`](https://andrew-farrey.github.io/easygit/reference/git.sandbox.md)
  stays on `main`.

- **[`git.template()`](https://andrew-farrey.github.io/easygit/reference/git.template.md)
  and
  [`git.template_new()`](https://andrew-farrey.github.io/easygit/reference/git.template.md)
  start a project from your institution’s template.** Tell easygit once
  where the templates live with
  `options(easygit.template_source = "git.mycompany.com/group/templates")`.
  [`git.template()`](https://andrew-farrey.github.io/easygit/reference/git.template.md)
  lists them (placeholders are marked `stub`), and
  `git.template_new("base", "my-project")` downloads one, leaves its
  history behind, applies the template’s own `template.yml` rules (skip,
  rename and replace, with `{{name}}` for the project name), starts a
  repository on the template’s own branch name (`main` or `master`) and
  makes one first commit on your computer. `create = TRUE, push = TRUE`
  also creates the project on the server and pushes. On GitHub, a
  repository marked as a template repository is generated by GitHub
  itself when you use `create = TRUE` on the same server
  (`method = "auto"`); everywhere else, and always on GitLab, easygit
  downloads the template. A new guide,
  [`vignette("templates")`](https://andrew-farrey.github.io/easygit/articles/templates.md),
  covers both using templates and writing `template.yml`.

- A new guide,
  [`vignette("workbench")`](https://andrew-farrey.github.io/easygit/articles/workbench.md),
  covers Posit Workbench and other Linux servers: installing, the “gert
  would not load” message,
  [`git.setup_libgit2()`](https://andrew-farrey.github.io/easygit/reference/git.setup_libgit2.md)
  and signing in. The README no longer carries a Status section; the
  known limitations, including that files cannot yet be attached to a
  release, are listed in
  [`vignette("happy-git-coverage")`](https://andrew-farrey.github.io/easygit/articles/happy-git-coverage.md).

- easygit loads the libgit2 that
  [`git.setup_libgit2()`](https://andrew-farrey.github.io/easygit/reference/git.setup_libgit2.md)
  built from its default folder without any `.Renviron` setting, so a
  project-level `.Renviron` cannot hide it. A custom `dir` is still
  found through the `EASYGIT_LIBGIT2` line, and setup warns when a
  project `.Renviron` would hide that line.

- [`git.setup_libgit2()`](https://andrew-farrey.github.io/easygit/reference/git.setup_libgit2.md)
  builds libgit2 into R’s per-user data folder for easygit (or a `dir`
  you choose) on a Linux server where the gert package will not load
  because the system lacks the library it needs, and registers it in
  `.Renviron` so every session finds it. No administrator rights are
  needed.

- easygit now asks for gert 2.4.0 or newer, which it always needed:
  `git.history(file =)`,
  [`git.revert()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md),
  [`git.discard()`](https://andrew-farrey.github.io/easygit/reference/git.discard.md)
  and the default-branch and global-ignore settings call functions that
  older gert releases lack and failed there with “unused argument”.
  Loading easygit warns if the installed gert is older.

- Loading easygit now says so when the gert package cannot be loaded
  (for example a missing system libgit2 on a server), with the reason
  and what to do, instead of staying silent and failing later.

- [`git.history()`](https://andrew-farrey.github.io/easygit/reference/git.history.md)
  explains “local only” commits whenever more than one commit is shown;
  the note never appeared before.

- [`git.init()`](https://andrew-farrey.github.io/easygit/reference/git.init.md)
  sets the first branch’s name without needing the `git` program, and
  rejects names that are not plain branch names.

- Example copies of environment files (`.Renviron.example`,
  `.env.sample`) are no longer treated as secrets, so
  [`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
  includes them. The real `.Renviron` and `.env` still are.

- **[`git.stage()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
  stages files, and
  [`git.add()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
  is the same command.** The RStudio Git pane calls it staging, and so
  do most people, so
  [`git.stage()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
  is the name the documentation and messages use.
  [`git.add()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
  stays for anyone who knows Git’s own command.

- **[`git.resolve()`](https://andrew-farrey.github.io/easygit/reference/git.resolve.md)
  settles conflicts by choosing a side.** For every clashing spot in
  every conflicted file it shows both versions and asks: keep mine, keep
  theirs, keep both, type the text for that spot yourself, edit the file
  yourself, or skip the file. “Mine” is always your own work, in a merge
  and in a rebase (where Git swaps the words). `git.resolve("mine")`,
  `"theirs"` or `"both"` settle every clash without questions, keeping
  the other side’s changes that did not clash; `whole_file = TRUE` takes
  an entire file from one side, after asking. Files deleted on one side,
  and binary files, ask which whole version stays.
  [`git.conflict_view()`](https://andrew-farrey.github.io/easygit/reference/git.resolve.md)
  lays the clashes out side by side in the Viewer pane (read-only,
  numbered like the questions), and `git.resolve(view = TRUE)` opens it
  first. The conflict messages now point at both. “Edit the file myself”
  opens the file in the RStudio editor, explains any marker lines still
  in it, and accepts a clash you have made identical on both sides.
  “Type the text for this spot myself” never shows a marker line: you
  type the replacement at the console and easygit writes it in.

- **Answering “no” is no longer an error.** Declining a “Continue?”
  question, or canceling a menu, now ends with a plain “Canceled.
  Nothing was changed.” at the console instead of `Error in ...` and a
  `last_trace()` hint. In scripts and inside
  [`tryCatch()`](https://rdrr.io/r/base/conditions.html) it is still an
  error (class `easygit_canceled`), so nothing that relied on it
  stopping is affected.

- **[`git.update()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md)
  catches a branch up in one command.** It fetches the server’s newest
  `main` (or the branch you name) and merges it into the branch you are
  on, stopping on conflicts for you to fix. A conflicting request’s
  explanation now points at it, so the fix is three steps instead of
  seven.

- **An unreachable server is reported as unreachable.** When easygit
  cannot identify a server because it does not answer at all (usually
  the VPN is off), it now says so and shows the connection error,
  instead of asking what kind of server it is and failing on the next
  line.

- **A merge the server will not do is explained.**
  [`git.mr_merge()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
  used to pass GitLab’s bare “HTTP 405 Method Not Allowed” through when
  a request had conflicts. It now looks at the request first, before
  asking you to confirm, and says why: conflicts (with the steps to fix
  them on your computer), a pipeline that must pass, a branch that needs
  rebasing, unresolved discussions, missing approval, and the GitHub
  equivalents. If the branch changed after easygit looked at it, it says
  that instead of failing with a 409. The confirmation question also
  reads better (“merge the branch of merge request 7 into its target
  branch in group/project”).

- **Read and join a request’s discussion.** `git.mr_show(12)`
  ([`git.pr_show()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md))
  prints a merge or pull request’s description and everything said about
  it, oldest first: comments, reviews (GitHub), and notes attached to a
  file, with the file named. It returns a tibble (`kind`, `author`,
  `created`, `body`, `file`).
  [`git.mr_comment()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
  ([`git.pr_comment()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md))
  adds to the discussion. Both accept a number or an exact title, like
  the other request commands.

- **Back into draft.**
  [`git.mr_draft()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
  ([`git.pr_draft()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md))
  is the reverse of
  [`git.mr_ready()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md):
  on GitLab it adds the `Draft:` prefix, on GitHub it uses the “convert
  to draft” action. It says so when the request is already a draft.

- **Issues you can change.**
  [`git.issue_edit()`](https://andrew-farrey.github.io/easygit/reference/git.issue.md)
  changes an issue’s title, description, labels (replace the set, or
  `add_labels` / `remove_labels`) and assignee (by username; `""`
  unassigns).
  [`git.issue_reopen()`](https://andrew-farrey.github.io/easygit/reference/git.issue.md)
  undoes
  [`git.issue_close()`](https://andrew-farrey.github.io/easygit/reference/git.issue.md).
  An unknown GitLab username is reported by name.

- **Releases.**
  [`git.release()`](https://andrew-farrey.github.io/easygit/reference/git.release.md)
  lists them, `git.release_show("v1.0.0")` reads the notes and files,
  `git.release_new("v1.0.0", notes = )` publishes one (on GitHub as a
  `draft` or `prerelease` if you like), and
  [`git.release_delete()`](https://andrew-farrey.github.io/easygit/reference/git.release.md)
  removes one, keeping the tag unless you ask for it to go too (which
  asks twice). If the tag is not on the server,
  [`git.release_new()`](https://andrew-farrey.github.io/easygit/reference/git.release.md)
  says so and offers `target = "main"` to let the server create it.

- `dev/github-smoke-test.R` is a step-by-step script for trying every
  GitHub path against a live account, the counterpart to the GitLab one.

- **Projects on the server, GitHub and GitLab alike.**
  [`git.project_new()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md)
  creates a project (and connects and pushes your repository, so you can
  move work onto an internal GitLab without leaving R);
  [`git.project_list()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md),
  [`git.project_fork()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md)
  and
  [`git.project_delete()`](https://andrew-farrey.github.io/easygit/reference/git.project_new.md)
  (asks twice and makes you type the name) complete the set.
  `git.repo_*()` are the GitHub-named aliases.

- **Sign-in that cannot leave push and pull behind.**
  [`git.auth_check()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
  now checks that the token is in Git’s credential store (“Token for
  push and pull”), not only that some token exists, and
  [`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
  offers to copy a token that lives only in `.Renviron`. A new token
  goes into Git’s store without a menu whenever the computer has one
  (`keep = "ask"` only asks when there is no store). Pushing, fetching
  and cloning no longer open Git Credential Manager or RStudio sign-in
  windows when the token is missing; they fail with an explanation
  instead.

- **A project with no pipelines is not an error.**
  [`git.ci.status()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md),
  [`git.ci.jobs()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md),
  [`git.ci.logs()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md),
  [`git.ci.errors()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md)
  and
  [`git.ci.artifacts()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md)
  now say “No pipelines found” with a hint (is there a `.gitlab-ci.yml`
  or a workflow file?) and carry on, so a script or a first look at a
  new project is not interrupted.
  [`git.ci.retry()`](https://andrew-farrey.github.io/easygit/reference/git.ci.run.md)
  and
  [`git.ci.cancel()`](https://andrew-farrey.github.io/easygit/reference/git.ci.run.md)
  still stop, because they cannot act on nothing.

- **Groups and subgroups.**
  [`git.group_new()`](https://andrew-farrey.github.io/easygit/reference/git.group_new.md)
  creates a GitLab group or subgroup,
  [`git.group_list()`](https://andrew-farrey.github.io/easygit/reference/git.group_new.md)
  lists the groups you belong to (or a group’s subgroups; on GitHub,
  your organizations), and
  [`git.group_delete()`](https://andrew-farrey.github.io/easygit/reference/git.group_new.md)
  removes one, asking twice and making you type its path because
  everything inside goes with it. GitHub has no subgroups and does not
  let a program create or delete an organization, so those commands stop
  there and say what to do instead.

- **A typical workflow, start to finish.** A new vignette,
  [`vignette("workflow")`](https://andrew-farrey.github.io/easygit/articles/workflow.md),
  follows one piece of work on GitHub or GitLab from sign-in to a merged
  request, including editing, adding, removing and renaming files,
  rebasing, conflicts, and the situations that usually go wrong.

- **Merge requests by title.**
  [`git.mr_merge()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md),
  [`git.mr_close()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
  and
  [`git.mr_checkout()`](https://andrew-farrey.github.io/easygit/reference/git.fork_sync.md)
  accept the request’s exact title as well as its number, so merging is
  one call instead of a lookup and a merge. Matching ignores case and a
  leading `Draft:`; no match, or two matches, stops with an explanation
  instead of guessing.
  [`git.mr_merge()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
  also shows the request’s title in its confirmation.

- **Read an issue’s comments.** `git.issue_show(7)` prints an issue’s
  description and every comment in order, and returns the conversation
  as a tibble (`kind`, `author`, `created`, `body`) so it can be
  filtered like any other. On GitLab, `system = TRUE` also includes the
  server’s automatic notes.
  [`git.issue()`](https://andrew-farrey.github.io/easygit/reference/git.issue.md)
  now shows how many comments each issue has.

- **Quieter pushes.** `git.tag_new(push = TRUE)` and the server-branch
  commands no longer print gert’s transfer lines or the credentials
  package’s “Looking up https credentials” line, and tag pushes and
  remote branch listings now get the same protection from surprise
  sign-in windows as the other pushes.

- **Merging works on servers that require the commit’s SHA.**
  [`git.mr_merge()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
  now tells GitLab which commit it is merging. Some servers insist on
  this (a group setting called “require SHA for merge”) and answered
  HTTP 400 “SHA must be provided when merging” otherwise. It is also a
  safeguard: if someone pushed to the branch after you reviewed it, the
  merge is refused instead of taking in changes nobody looked at.

- **[`git.commit_push()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
  no longer says “run
  [`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)”**
  a moment before it pushes. That hint now appears only after a plain
  [`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md).

- **Drafts, start to finish.**
  [`git.mr_ready()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
  ([`git.pr_ready()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md))
  marks a draft merge request or pull request ready for review, so it
  can be merged: on GitLab it removes the `Draft:` prefix from the
  title, on GitHub it uses the “ready for review” action.
  [`git.mr_merge()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
  says plainly when a request is still a draft, which the server will
  not merge, and points to
  [`git.mr_ready()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md).
  The help page for
  [`git.mr()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md)
  now walks through a request’s life, from opening it as a draft to
  merging it.

- **Issues:**
  [`git.issue()`](https://andrew-farrey.github.io/easygit/reference/git.issue.md),
  [`git.issue_new()`](https://andrew-farrey.github.io/easygit/reference/git.issue.md),
  [`git.issue_comment()`](https://andrew-farrey.github.io/easygit/reference/git.issue.md),
  [`git.issue_close()`](https://andrew-farrey.github.io/easygit/reference/git.issue.md).

- **Everyday Git from Happy Git with R:** `git.tag*()`,
  [`git.ignore()`](https://andrew-farrey.github.io/easygit/reference/git.ignore.md),
  [`git.amend()`](https://andrew-farrey.github.io/easygit/reference/git.amend.md),
  [`git.restore()`](https://andrew-farrey.github.io/easygit/reference/git.amend.md),
  `git.diff(from =, to =)`,
  [`git.upstream()`](https://andrew-farrey.github.io/easygit/reference/git.remote_rename.md),
  [`git.branch_rename()`](https://andrew-farrey.github.io/easygit/reference/git.remote_rename.md),
  [`git.default_branch()`](https://andrew-farrey.github.io/easygit/reference/git.remote_rename.md),
  [`git.remote_rename()`](https://andrew-farrey.github.io/easygit/reference/git.remote_rename.md),
  [`git.remote_set_url()`](https://andrew-farrey.github.io/easygit/reference/git.remote_rename.md),
  [`git.remote_protocol()`](https://andrew-farrey.github.io/easygit/reference/git.remote_rename.md),
  [`git.remote_remove()`](https://andrew-farrey.github.io/easygit/reference/git.remote_rename.md),
  [`git.fork_sync()`](https://andrew-farrey.github.io/easygit/reference/git.fork_sync.md),
  [`git.mr_checkout()`](https://andrew-farrey.github.io/easygit/reference/git.fork_sync.md)
  /
  [`git.pr_checkout()`](https://andrew-farrey.github.io/easygit/reference/git.fork_sync.md),
  `git.pull(stash = TRUE)`, and `git.clone("owner/name", host = )`.

- [`git.sitrep()`](https://andrew-farrey.github.io/easygit/reference/git.sitrep.md)
  reports who you are, where each branch pushes, and whether each remote
  is yours, someone else’s or your fork
  ([`git.project()`](https://andrew-farrey.github.io/easygit/reference/git.project.md)
  gains `role`, `can_push` and `fork_of`).
  [`git.browse()`](https://andrew-farrey.github.io/easygit/reference/git.browse.md)
  can open issues, commits and tags.

- [`git.init()`](https://andrew-farrey.github.io/easygit/reference/git.init.md)
  and
  [`git.clone()`](https://andrew-farrey.github.io/easygit/reference/git.init.md)
  warn about cloud-synced folders and nested repositories.

- `git.push(remote = )` to a second remote (for example a new server) is
  now treated as a first-time publish there.

- **SSH keys from R:**
  [`git.ssh_key_new()`](https://andrew-farrey.github.io/easygit/reference/git.ssh_key_new.md)
  creates a key and registers it with your account,
  [`git.ssh_key_add()`](https://andrew-farrey.github.io/easygit/reference/git.ssh_key_new.md)
  registers an existing one,
  [`git.ssh_test()`](https://andrew-farrey.github.io/easygit/reference/git.ssh_key_new.md)
  checks the sign-in, and `git.auth(method = "ssh")` now offers to do
  all of it.

- **Branches on the server:**
  [`git.branch_delete_remote()`](https://andrew-farrey.github.io/easygit/reference/git.branch_delete_remote.md),
  [`git.project_default_branch()`](https://andrew-farrey.github.io/easygit/reference/git.branch_delete_remote.md),
  and `git.branch_rename(server = TRUE)`, which publishes the new name,
  moves the default branch and deletes the old name.

- New guides:
  [`vignette("github-gitlab")`](https://andrew-farrey.github.io/easygit/articles/github-gitlab.md)
  and
  [`vignette("happy-git-coverage")`](https://andrew-farrey.github.io/easygit/articles/happy-git-coverage.md)
  (what is covered, and the known limitations).

- **When the remote has moved on.**
  [`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
  and
  [`git.commit_push()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
  no longer just refuse when the remote has commits you lack.
  Interactively they show both sides (what is new on the remote, what is
  only on your computer), ask whether to **merge** or **rebase**,
  combine the work and then push. In scripts, `if_behind = "merge"` or
  `"rebase"` answers in advance, and the default still stops with an
  explanation.
  [`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
  gains `rebase = TRUE` and the same question, and `confirm`.

- [`git.continue()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md)
  and
  [`git.abort()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md)
  finish or abandon a merge, rebase or revert that stopped on conflicts.
  [`git.continue()`](https://andrew-farrey.github.io/easygit/reference/git.continue.md)
  will not carry on while a file still has conflicts or leftover
  `<<<<<<<` marker lines.
  [`git.status()`](https://andrew-farrey.github.io/easygit/reference/git.status.md)
  says when one is in progress.

- [`git.rebase()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md)
  and rebasing pulls/pushes now stop at a conflict so it can be fixed
  (using the `git` program), instead of failing with nothing to go on.

- `git.merge(ff = )` controls fast-forwarding (`"auto"`, `"only"`,
  `"never"`).

- **Undo.**
  [`git.undo()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
  takes back the last commit, pull, merge or rebase (and refuses for
  anything already pushed);
  [`git.revert()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
  safely cancels a pushed commit with a new one;
  [`git.reset()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
  moves the branch back (`"hard"` asks twice);
  [`git.reflog()`](https://andrew-farrey.github.io/easygit/reference/git.undo.md)
  lists where the branch has been.

- Fixed: a file that was staged and then edited again was shown as
  staged only, so
  [`git.add()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
  did nothing and
  [`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
  silently left the later edits out. They now show as unstaged, and
  [`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
  says when it left some out.

- Fixed: a merge where one side deleted a file the other edited crashed
  R (a libgit2 problem in
  [`gert::git_conflicts()`](https://docs.ropensci.org/gert/reference/git_merge.html)).
  Conflicts are now read through the `git` program.

- [`git.auth_check()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
  now says explicitly when it is falling back to `github.com` because
  the project has no single remote, instead of seeming to check a server
  you did not ask for.

- `git.mr(state = "merged")` (and `"closed"`) now pages through the
  server’s list until it has found the requested number, instead of
  filtering one page and silently returning fewer results.

- Core workflow:
  [`git.status()`](https://andrew-farrey.github.io/easygit/reference/git.status.md),
  [`git.diff()`](https://andrew-farrey.github.io/easygit/reference/git.diff.md),
  [`git.history()`](https://andrew-farrey.github.io/easygit/reference/git.history.md),
  [`git.stage()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md)
  or
  [`git.add()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md),
  [`git.unstage()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md),
  [`git.commit()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md),
  [`git.commit_push()`](https://andrew-farrey.github.io/easygit/reference/git.commit.md),
  [`git.discard()`](https://andrew-farrey.github.io/easygit/reference/git.discard.md).

- Collaboration:
  [`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md),
  [`git.pull()`](https://andrew-farrey.github.io/easygit/reference/git.push.md),
  [`git.fetch()`](https://andrew-farrey.github.io/easygit/reference/git.push.md),
  [`git.remote()`](https://andrew-farrey.github.io/easygit/reference/git.remote.md),
  [`git.remote_add()`](https://andrew-farrey.github.io/easygit/reference/git.remote.md),
  [`git.clone()`](https://andrew-farrey.github.io/easygit/reference/git.init.md),
  [`git.init()`](https://andrew-farrey.github.io/easygit/reference/git.init.md),
  [`git.identity()`](https://andrew-farrey.github.io/easygit/reference/git.identity.md).

- Branching:
  [`git.branch()`](https://andrew-farrey.github.io/easygit/reference/git.branch.md),
  [`git.branch_new()`](https://andrew-farrey.github.io/easygit/reference/git.branch.md),
  [`git.switch()`](https://andrew-farrey.github.io/easygit/reference/git.branch.md),
  [`git.branch_delete()`](https://andrew-farrey.github.io/easygit/reference/git.branch.md),
  [`git.merge()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md),
  [`git.merge_abort()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md),
  [`git.conflicts()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md),
  [`git.rebase()`](https://andrew-farrey.github.io/easygit/reference/git.merge.md);
  stashing with
  [`git.stash()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md),
  [`git.stash_list()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md),
  [`git.stash_pop()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md),
  [`git.stash_drop()`](https://andrew-farrey.github.io/easygit/reference/git.stash.md).

- Authentication for GitHub, GitLab and enterprise hosts over HTTPS and
  SSH:
  [`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md),
  [`git.auth_check()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md),
  [`git.auth_status()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md),
  [`git.auth_remove()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md).
  [`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
  first checks Git, your identity, credential storage, the token,
  whether the server accepts it, and its permissions; stops if all is
  well; otherwise fixes only what is missing. It reuses existing
  credentials (including a GitHub CLI sign-in, with your say-so) and
  uses
  [`usethis::create_github_token()`](https://usethis.r-lib.org/reference/github-token.html)
  for github.com. With no `host`, it uses the server of the project’s
  remote, or offers a list.

- [`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
  can keep the token in `~/.Renviron` instead of, or as well as, Git’s
  credential store (`keep = "renviron"` or `"both"`, or choose when
  asked). The token is checked before it is written; the line is
  permanent until you overwrite it or run
  [`git.auth_remove()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md);
  the file is plain text, and easygit says so. The variable is named for
  the server (`GITLAB_PAT_GIT_MYCOMPANY_COM`), so tokens for different
  servers never mix, and a generic `GITLAB_PAT` is no longer sent to
  servers other than gitlab.com (it used to be tried on every GitLab,
  including internal ones with a different token).

- The test suite is non-interactive by default and restores every option
  it sets, so running `devtools::test()` from RStudio no longer asks
  questions or leaves settings behind.

- The token walkthrough is step by step: it checks the server is
  reachable (VPN hint), shows four short steps naming the exact buttons
  and scopes for GitHub, GitLab or other servers, pauses between them,
  checks the pasted token for common slips, explains likely causes if
  the server rejects it, and lets you retry up to three times.

- CI/CD for GitLab CI and GitHub Actions through one vocabulary:
  [`git.ci.status()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md),
  [`git.ci.history()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md),
  [`git.ci.jobs()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md),
  [`git.ci.logs()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md),
  [`git.ci.errors()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md),
  [`git.ci.artifacts()`](https://andrew-farrey.github.io/easygit/reference/git.ci.md),
  and confirmed
  [`git.ci.run()`](https://andrew-farrey.github.io/easygit/reference/git.ci.run.md),
  [`git.ci.retry()`](https://andrew-farrey.github.io/easygit/reference/git.ci.run.md),
  [`git.ci.cancel()`](https://andrew-farrey.github.io/easygit/reference/git.ci.run.md).

- Merge requests (GitLab) and pull requests (GitHub):
  [`git.mr()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md),
  [`git.mr_new()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md),
  [`git.mr_merge()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md),
  [`git.mr_close()`](https://andrew-farrey.github.io/easygit/reference/git.mr.md),
  with `git.pr*()` aliases.

- The provider is detected from the project’s remote, including
  self-hosted servers (probed, then remembered). With remotes on several
  servers easygit asks which to use
  ([`git.remote_use()`](https://andrew-farrey.github.io/easygit/reference/git.remote_use.md));
  [`git.provider()`](https://andrew-farrey.github.io/easygit/reference/git.provider.md)
  declares a host GitLab or GitHub.
  [`git.project()`](https://andrew-farrey.github.io/easygit/reference/git.project.md)
  and
  [`git.browse()`](https://andrew-farrey.github.io/easygit/reference/git.browse.md)
  show or open the project on the server.

- [`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
  detects when Git has no credential store (common on Linux servers such
  as Posit Workbench) and offers to set one up (memory cache, or a
  home-folder file after an explicit second confirmation).
  [`git.auth_status()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
  reports the credential-storage state.

- [`git.push()`](https://andrew-farrey.github.io/easygit/reference/git.push.md)
  now defaults to `origin` rather than the alphabetically first remote
  when a new branch has no upstream.

- Safety rails: confirmation (and double confirmation) for destructive
  actions, secret-file protection when staging, no silent merges or
  conflict resolution.

- [`git.help()`](https://andrew-farrey.github.io/easygit/reference/git.help.md)
  prints the whole vocabulary;
  [`git.sandbox()`](https://andrew-farrey.github.io/easygit/reference/git.sandbox.md)
  builds a practice repository; a load message keeps `.Rprofile` use
  visible.
