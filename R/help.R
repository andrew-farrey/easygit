#' The easygit vocabulary at a glance
#'
#' `git.help()` prints every easygit command grouped by what you are trying to
#' do, so you can learn the whole vocabulary in one screen. Pass a keyword to
#' filter.
#'
#' @param topic Optional word to filter by, for example `"branch"` or
#'   `"push"`.
#'
#' @return A tibble with columns `group`, `command` and `description`,
#'   invisibly.
#' @family information
#' @export
#' @examples
#' git.help()
#' git.help("branch")
git.help <- function(topic = NULL) {
  cat_ <- command_catalog()
  if (!is.null(topic)) {
    keep <- grepl(
      topic,
      paste(cat_$command, cat_$description, cat_$group),
      ignore.case = TRUE
    )
    cat_ <- cat_[keep, , drop = FALSE]
    if (nrow(cat_) == 0) {
      cli::cli_alert_info(
        "Nothing matches {.val {topic}}. Run {.code git.help()} for everything."
      )
      return(invisible(cat_))
    }
  }
  groups <- unique(cat_$group)
  width <- max(nchar(cat_$command)) + 2L
  for (g in groups) {
    cli::cat_line(cli::style_bold(cli::col_cyan(g)))
    rows <- cat_[cat_$group == g, , drop = FALSE]
    for (i in seq_len(nrow(rows))) {
      cli::cat_line(
        "  ",
        format(rows$command[i], width = width),
        rows$description[i]
      )
    }
    cli::cat_line()
  }
  cli::cat_line(cli::format_inline(
    "Details for any command: {.code ?git.commit}. Guides: {.code vignette(\"easygit\")}. Not sure what a word means? {.code git.glossary(\"stash\")}"
  ))
  invisible(cat_)
}

command_catalog <- function() {
  rows <- list(
    c(
      "Look around",
      "git.status()",
      "What changed? Branch, unpushed commits, files"
    ),
    c(
      "Look around",
      "git.glossary(\"word\")",
      "What does this Git word mean? Plain-language definitions"
    ),
    c(
      "Look around",
      "git.diff()",
      "Line-by-line changes (what = all/staged/unstaged)"
    ),
    c(
      "Look around",
      "git.history()",
      "Recent commits; flags ones not pushed yet"
    ),
    c(
      "Look around",
      "git.parents()",
      "Compare a commit with each numbered parent"
    ),
    c(
      "Look around",
      "git.help()",
      "Print this list (git.help(\"branch\") filters it)"
    ),
    c(
      "Save your work",
      "git.commit(\"message\")",
      "Save a snapshot on your computer"
    ),
    c(
      "Save your work",
      "git.commit_push(\"message\")",
      "Save and share in one step"
    ),
    c(
      "Save your work",
      "git.stage() / git.add() / git.unstage()",
      "Choose exactly which files to commit (git.add() is git.stage() by Git's name)"
    ),
    c(
      "Save your work",
      "git.discard()",
      "Throw away uncommitted edits (asks first)"
    ),
    c(
      "Undo",
      "git.undo()",
      "Take back the last commit, pull, merge or rebase (asks first)"
    ),
    c(
      "Undo",
      "git.revert()",
      "Cancel out an already-pushed commit with a new one"
    ),
    c(
      "Undo",
      "git.reset(\"HEAD~1\")",
      "Move the branch back to an earlier commit (hard mode asks twice)"
    ),
    c(
      "Undo",
      "git.reflog()",
      "Where your branch has been recently; find lost work"
    ),
    c(
      "Save your work",
      "git.stash() / git.stash_pop()",
      "Shelve your edits (kept, not deleted); pop puts them back"
    ),
    c(
      "Save your work",
      "git.stash_list() / git.stash_drop()",
      "See what is on the shelf; drop throws a stash away for good"
    ),
    c("Share", "git.push()", "Upload your commits"),
    c(
      "Share",
      "git.pull()",
      "Download and bring in new commits (merge = / rebase = when you diverged)"
    ),
    c("Share", "git.fetch()", "Check for new commits without changing files"),
    c(
      "Share",
      "git.remote() / git.remote_add()",
      "See or connect GitHub/GitLab addresses"
    ),
    c("Branches", "git.branch()", "List branches"),
    c("Branches", "git.branch_new(\"name\")", "Start a branch"),
    c("Branches", "git.switch(\"name\")", "Move to another branch"),
    c(
      "Branches",
      "git.cherry(\"main\")",
      "Compare this branch's patches with main"
    ),
    c(
      "Branches",
      "git.cherry_pick(\"id\")",
      "Copy commits or ranges onto this branch"
    ),
    c(
      "Branches",
      "git.cherry_skip()",
      "Skip a paused commit and continue on this branch"
    ),
    c(
      "Branches",
      "git.merge(\"name\")",
      "Bring a branch into this one (ff = for fast-forward control)"
    ),
    c(
      "Branches",
      "git.update()",
      "Catch this branch up with the server's main branch"
    ),
    c(
      "Branches",
      "git.rebase()",
      "Replay your commits on top of another branch"
    ),
    c(
      "Branches",
      "git.conflicts()",
      "List files with unresolved merge conflicts"
    ),
    c(
      "Branches",
      "git.resolve()",
      "Settle a merge conflict: pick mine, theirs, both or type it at each clash"
    ),
    c(
      "Branches",
      "git.conflict_view()",
      "See each merge conflict side by side in the Viewer pane"
    ),
    c(
      "Branches",
      "git.continue() / git.abort()",
      "Finish, or back out of, a merge or rebase that hit conflicts"
    ),
    c(
      "Branches",
      "git.merge_abort()",
      "Back out of a conflicted merge (git.abort() does the same)"
    ),
    c(
      "Branches",
      "git.branch_delete(\"name\")",
      "Remove a branch (asks first)"
    ),
    c(
      "CI/CD (GitLab CI, GitHub Actions)",
      "git.ci.status()",
      "How is my branch's latest pipeline doing?"
    ),
    c(
      "CI/CD (GitLab CI, GitHub Actions)",
      "git.ci.errors()",
      "Why did it fail? Error lines from failed jobs"
    ),
    c(
      "CI/CD (GitLab CI, GitHub Actions)",
      "git.ci.history()",
      "Recent pipelines / workflow runs"
    ),
    c(
      "CI/CD (GitLab CI, GitHub Actions)",
      "git.ci.jobs()",
      "Jobs of one pipeline"
    ),
    c("CI/CD (GitLab CI, GitHub Actions)", "git.ci.logs()", "Read a job's log"),
    c(
      "CI/CD (GitLab CI, GitHub Actions)",
      "git.ci.tests()",
      "Which tests failed"
    ),
    c(
      "CI/CD (GitLab CI, GitHub Actions)",
      "git.ci.artifacts()",
      "List or download build artifacts"
    ),
    c(
      "CI/CD (GitLab CI, GitHub Actions)",
      "git.ci.run() / git.ci.retry()",
      "Start or retry a pipeline (asks first)"
    ),
    c(
      "CI/CD (GitLab CI, GitHub Actions)",
      "git.ci.cancel()",
      "Stop a running pipeline (asks first)"
    ),
    c(
      "Merge / pull requests",
      "git.mr()",
      "List merge requests (GitLab) / pull requests (GitHub)"
    ),
    c(
      "Merge / pull requests",
      "git.mr_new(\"title\")",
      "Open one from your current branch (asks first)"
    ),
    c(
      "Merge / pull requests",
      "git.mr_show(id)",
      "Read one request: its description and the whole discussion"
    ),
    c(
      "Merge / pull requests",
      "git.mr_comment(id, \"text\")",
      "Add a comment to a request (asks first)"
    ),
    c(
      "Merge / pull requests",
      "git.mr_ready(id) / git.mr_draft(id)",
      "Mark a draft ready for review, or put a request back into draft (asks first)"
    ),
    c(
      "Merge / pull requests",
      "git.mr_merge(id) / git.mr_close(id)",
      "Merge or close one, by number or exact title (asks first)"
    ),
    c(
      "Merge / pull requests",
      "git.pr() / git.pr_new() / git.pr_show() / git.pr_comment() / git.pr_ready() / git.pr_draft() / git.pr_merge() / git.pr_close()",
      "Same commands, GitHub names"
    ),
    c(
      "Project on the server",
      "git.project()",
      "Default branch, visibility, URL"
    ),
    c(
      "Project on the server",
      "git.browse()",
      "Open the project, pipelines or MRs in your browser"
    ),
    c(
      "Project on the server",
      "git.remote_use() / git.provider()",
      "Choose a remote; declare a server GitLab or GitHub"
    ),
    c(
      "Project on the server",
      "git.project_new(\"name\")",
      "Create a project on GitLab/GitHub and connect it (asks first)"
    ),
    c(
      "Project on the server",
      "git.project_list()",
      "Projects you can reach (search = , group = )"
    ),
    c(
      "Project on the server",
      "git.project_fork()",
      "Copy a project into your own space (asks first)"
    ),
    c(
      "Project on the server",
      "git.group_new(\"name\", parent = ) / git.group_list() / git.group_delete()",
      "Create, list or delete GitLab groups and subgroups (asks first); on GitHub, list organizations"
    ),
    c(
      "Project on the server",
      "git.project_delete()",
      "Permanently delete a project (asks twice, type its name)"
    ),
    c(
      "Project on the server",
      "git.repo_new() / git.repo_list() / git.repo_fork() / git.repo_delete()",
      "Same commands, GitHub names"
    ),
    c(
      "Issues",
      "git.issue()",
      "List issues, with comment counts (GitLab and GitHub)"
    ),
    c(
      "Issues",
      "git.issue_show(id)",
      "Read one issue: its description and every comment"
    ),
    c(
      "Issues",
      "git.issue_new(\"title\")",
      "Open an issue (asks first)"
    ),
    c(
      "Issues",
      "git.issue_comment(id, \"text\") / git.issue_close(id) / git.issue_reopen(id)",
      "Comment on, close or reopen an issue (asks first)"
    ),
    c(
      "Issues",
      "git.issue_edit(id, title = , labels = , assignee = )",
      "Change an issue's title, description, labels or assignee (asks first)"
    ),
    c(
      "Project on the server",
      "git.sitrep()",
      "Who am I, where do I push, is it mine/theirs/a fork? (tibble)"
    ),
    c(
      "Save your work",
      "git.amend()",
      "Fold new edits into your last unpushed commit"
    ),
    c(
      "Save your work",
      "git.restore(\"file\", from = \"HEAD~2\")",
      "Bring back a file as it was in an earlier commit"
    ),
    c(
      "Save your work",
      "git.tag() / git.tag_new(\"v1.0\") / git.tag_delete()",
      "Name a moment in history (release, submission)"
    ),
    c(
      "Save your work",
      "git.release() / git.release_show(\"v1.0\") / git.release_new(\"v1.0\") / git.release_delete()",
      "List, read, publish or delete a release page for a tag (GitHub and GitLab; asks first)"
    ),
    c(
      "Save your work",
      "git.ignore(\"pattern\")",
      "Add to .gitignore (global = TRUE for all projects)"
    ),
    c(
      "Share",
      "git.remote_rename() / git.remote_set_url() / git.remote_remove()",
      "Tidy your remotes"
    ),
    c(
      "Share",
      "git.remote_protocol(\"origin\", \"ssh\")",
      "Switch a remote between HTTPS and SSH"
    ),
    c(
      "Share",
      "git.upstream()",
      "Which remote branch does each branch follow? (set with to =)"
    ),
    c(
      "Share",
      "git.fork_sync()",
      "Bring the original project's new commits into your fork"
    ),
    c(
      "Branches",
      "git.branch_rename()",
      "Rename a branch (server = TRUE renames it on GitHub/GitLab too)"
    ),
    c(
      "Branches",
      "git.branch_delete_remote(\"name\")",
      "Delete a branch from the server (asks first)"
    ),
    c(
      "Project on the server",
      "git.project_default_branch(\"main\")",
      "Show or change the project's default branch"
    ),
    c(
      "Sign in",
      "git.ssh_key_new() / git.ssh_key_add() / git.ssh_test()",
      "Create, register and test an SSH key"
    ),
    c(
      "Merge / pull requests",
      "git.mr_checkout(id) / git.pr_checkout(id)",
      "Download a request's code as a local branch to review"
    ),
    c(
      "Set up",
      "git.default_branch(\"main\")",
      "Name the first branch of every new repository"
    ),
    c(
      "Set up",
      "git.identity(\"Name\", \"email\")",
      "Tell Git who you are (once)"
    ),
    c(
      "Set up",
      "git.init() / git.clone(\"url\")",
      "Start or download a repository"
    ),
    c(
      "Set up",
      "git.template() / git.template_new(\"base\", \"name\")",
      "List your institution's templates; start a project from one"
    ),
    c(
      "Set up",
      "git.setup_libgit2()",
      "On a Linux server where gert will not load, build the library it needs in your own folder"
    ),
    c("Set up", "git.sandbox()", "A throwaway practice repository"),
    c(
      "Sign in",
      "git.auth()",
      "Guided sign-in to GitHub / GitLab / enterprise"
    ),
    c(
      "Sign in",
      "git.auth_check()",
      "Checklist of what is set up (changes nothing)"
    ),
    c("Sign in", "git.auth_status()", "Check what is connected"),
    c("Sign in", "git.auth_remove()", "Sign out")
  )
  out <- do.call(
    rbind,
    lapply(rows, function(r) {
      tibble::tibble(group = r[1], command = r[2], description = r[3])
    })
  )
  out
}
