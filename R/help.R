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
    "Details for any command: {.code ?git.commit}. Guides: {.code vignette(\"easygit\")}"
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
      "git.add() / git.unstage()",
      "Choose exactly which files to commit"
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
      "Shelve unfinished work, bring it back"
    ),
    c(
      "Save your work",
      "git.stash_list() / git.stash_drop()",
      "See or delete what is on the shelf"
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
      "git.merge(\"name\")",
      "Bring a branch into this one (ff = for fast-forward control)"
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
      "git.mr_merge(id) / git.mr_close(id)",
      "Merge or close one (asks first)"
    ),
    c(
      "Merge / pull requests",
      "git.pr() / git.pr_new() / git.pr_merge() / git.pr_close()",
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
      "Set up",
      "git.identity(\"Name\", \"email\")",
      "Tell Git who you are (once)"
    ),
    c(
      "Set up",
      "git.init() / git.clone(\"url\")",
      "Start or download a repository"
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
