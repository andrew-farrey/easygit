#' What the Git words mean
#'
#' `git.glossary()` explains the words Git and easygit use, in plain language,
#' without leaving R. Run it with no arguments for every word, or pass a word
#' (or part of one) to look it up. Each entry says what the word means and which
#' easygit command to reach for.
#'
#' Every help page in easygit explains the words it uses. This page collects
#' them in one place for when you meet a word you do not know, such as in a
#' message on the console.
#'
#' @param term Optional word to look up, for example `"stash"`, `"HEAD"` or
#'   `"upstream"`. Matches part of a word and ignores capital letters. It also
#'   matches words inside the explanations, so `"server"` finds every entry
#'   that mentions one.
#'
#' @return A tibble with columns `term`, `meaning` and `command`, invisibly.
#' @family information
#' @export
#' @examples
#' git.glossary("stash")
#' git.glossary("HEAD")
#' git.glossary()
git.glossary <- function(term = NULL) {
  entries <- glossary_entries()
  if (!is.null(term)) {
    rlang::check_string(term)
    needle <- tolower(term)
    in_term <- grepl(needle, tolower(entries$term), fixed = TRUE)
    in_meaning <- grepl(needle, tolower(entries$meaning), fixed = TRUE)
    # Entries that start with the word come first, then other entries named
    # for it, then entries that only mention it in their explanation.
    rank <- rep(3L, nrow(entries))
    rank[in_term] <- 2L
    rank[startsWith(tolower(entries$term), needle)] <- 1L
    keep <- which(in_term | in_meaning)
    entries <- entries[keep[order(rank[keep])], , drop = FALSE]
    if (nrow(entries) == 0) {
      cli::cli_alert_info(
        "No entry matches {.val {term}}. Run {.code git.glossary()} to see every word."
      )
      return(invisible(entries))
    }
  }
  for (i in seq_len(nrow(entries))) {
    cli::cat_line(cli::style_bold(cli::col_cyan(entries$term[i])))
    cli::cat_line(cli::ansi_strwrap(
      entries$meaning[i],
      width = 76,
      indent = 2,
      exdent = 2
    ))
    if (nzchar(entries$command[i])) {
      cli::cat_line(
        "  ",
        cli::format_inline("Try: {.code {entries$command[i]}}")
      )
    }
    cli::cat_line()
  }
  invisible(entries)
}

glossary_entries <- function() {
  rows <- list(
    c(
      "repository",
      "A project folder that Git keeps the full history of. Often shortened to \"repo\". Every easygit command works on the repository you are in, or on the one you name with `repo =`.",
      "git.init()"
    ),
    c(
      "working folder",
      "The files you can see and edit right now. Git compares them with your last commit to tell what you have changed.",
      "git.status()"
    ),
    c(
      "commit",
      "A saved snapshot of your project at one moment, with a message saying what changed. A commit lives on your computer only. Nothing is shared with anyone until you push.",
      "git.commit()"
    ),
    c(
      "stage / staged",
      "Choosing which edited files go into your next commit. A file you have staged is waiting in line. easygit stages for you when you commit, so you rarely need this by hand.",
      "git.stage()"
    ),
    c(
      "untracked file",
      "A brand-new file that Git has never been told about. It is not part of any commit until you add it.",
      "git.add()"
    ),
    c(
      "commit id (SHA)",
      "The long code of letters and numbers that names one commit, like 4d3a9f2. The first seven characters are enough. Copy one from your history when a command asks for a commit.",
      "git.history()"
    ),
    c(
      "push",
      "Upload your commits to the server (GitHub, GitLab or another host) so others can see them and so they are backed up.",
      "git.push()"
    ),
    c(
      "pull",
      "Download new commits from the server and bring them into your branch. It is fetch plus merge in one step.",
      "git.pull()"
    ),
    c(
      "fetch",
      "Look at what is new on the server without changing any of your files. It is a safe way to check before you pull.",
      "git.fetch()"
    ),
    c(
      "remote",
      "A copy of your repository that lives on a server. A repository can have several remotes. They are known by short names such as origin.",
      "git.remote()"
    ),
    c(
      "origin",
      "The usual name for your main remote: the server copy you cloned from or first connected to. It is only a name, so a project can use something else.",
      "git.remote()"
    ),
    c(
      "upstream",
      "Two related meanings. For a branch, its upstream is the server branch it follows, which is what push and pull use by default. For a fork, an upstream remote is the original project you forked from.",
      "git.upstream()"
    ),
    c(
      "ahead / behind",
      "How your branch compares with the server's copy. Ahead means you have commits the server lacks, so you should push. Behind means the server has commits you lack, so you should pull. Both means you have each moved on.",
      "git.status()"
    ),
    c(
      "branch",
      "A parallel line of work inside one repository. You can experiment on a branch without disturbing the main line, then merge it back when it is ready.",
      "git.branch()"
    ),
    c(
      "main",
      "The name of the primary branch in most new projects. Older projects often call it master. It is only a name.",
      "git.default_branch()"
    ),
    c(
      "HEAD",
      "The commit you are on right now, the latest one on your current branch. HEAD~1 means one commit before it, HEAD~2 means two before it, and so on. These are how you point at the recent past.",
      "git.history()"
    ),
    c(
      "merge",
      "Combine another branch's commits into the one you are on. If both changed the same lines, Git cannot choose and reports a conflict.",
      "git.merge()"
    ),
    c(
      "conflict",
      "Two sets of changes touched the same lines, and Git cannot tell which to keep. It stops and waits for you to choose. easygit lists the files and walks you through each one.",
      "git.resolve()"
    ),
    c(
      "fast-forward",
      "A merge that needs no new commit, because your branch has nothing the other branch lacks, so Git just moves it forward to catch up. It is the cleanest kind of update.",
      "git.merge()"
    ),
    c(
      "rebase",
      "Another way to combine branches. Instead of joining them with a merge commit, it lifts your commits and replays them on top of the newest work, which gives a straight history. It makes new copies of your commits, so only rebase commits you have not pushed.",
      "git.rebase()"
    ),
    c(
      "stash",
      "A shelf for unfinished work. Stashing saves your uncommitted edits there and puts your files back to the last commit. The edits are kept, not deleted, until you ask for them back. Handy before a pull.",
      "git.stash()"
    ),
    c(
      "pop (stash pop)",
      "Take the newest stash off the shelf and put its edits back into your files. Once restored, that stash is gone from the shelf.",
      "git.stash_pop()"
    ),
    c(
      "drop (stash drop)",
      "Throw a stash away without restoring it. The shelved edits are lost for good, so easygit asks first.",
      "git.stash_drop()"
    ),
    c(
      "discard",
      "Throw away your uncommitted edits and put files back the way they were at the last commit. Unlike a stash, nothing is kept, and it cannot be undone.",
      "git.discard()"
    ),
    c(
      "amend",
      "Fold new edits, or a better message, into your most recent commit instead of making another one. Only do this for commits you have not pushed.",
      "git.amend()"
    ),
    c(
      "undo",
      "Step your branch back one move. Git rarely loses anything, so most mistakes can be taken back.",
      "git.undo()"
    ),
    c(
      "revert",
      "Undo an earlier commit by adding a new commit that does the opposite. History stays intact, which makes it the safe choice for commits you have already pushed.",
      "git.revert()"
    ),
    c(
      "reset",
      "Move your branch back to an earlier commit. A soft reset keeps your edits, ready to commit again. A mixed reset keeps them but unstages them. A hard reset throws them away, so it asks twice.",
      "git.reset()"
    ),
    c(
      "reflog",
      "Git's diary of where your branch has been. If a commit seems lost, it is usually still listed here and can be recovered.",
      "git.reflog()"
    ),
    c(
      "tag",
      "A permanent, human-friendly name for one commit, such as v1.0.3 or submitted-to-journal. Unlike a branch, it never moves.",
      "git.tag_new()"
    ),
    c(
      "clone",
      "Download a full copy of a repository, with all its history, from a server to your computer.",
      "git.clone()"
    ),
    c(
      "fork",
      "Your own copy of someone else's project on the server. You can change it freely and ask the original authors to take your changes with a pull request.",
      "git.project_fork()"
    ),
    c(
      "pull request / merge request",
      "A request asking a team to review a branch and merge it. GitHub calls it a pull request. GitLab calls it a merge request. easygit uses one vocabulary for both.",
      "git.mr_new()"
    ),
    c(
      "issue",
      "A tracked task, bug report or question attached to a project on GitHub or GitLab.",
      "git.issue_new()"
    ),
    c(
      "pipeline / CI",
      "CI (continuous integration) means the server automatically runs your tests and checks every time you push. A pipeline is one such run, made of jobs.",
      "git.ci.status()"
    ),
    c(
      "job",
      "One step inside a pipeline, such as running the tests or building the documentation. Each job passes or fails on its own.",
      "git.ci.jobs()"
    ),
    c(
      "artifact",
      "A file a job produced and the server kept for you to download, such as a report or a built package.",
      "git.ci.artifacts()"
    ),
    c(
      "test report",
      "The list of each automated test and whether it passed. GitLab builds one from the JUnit result files (a standard XML format) that a job hands over.",
      "git.ci.tests()"
    ),
    c(
      "annotation",
      "On GitHub, a problem a job pinned to a particular line of a file, such as a failed test or a warning.",
      "git.ci.tests()"
    ),
    c(
      "child pipeline",
      "A pipeline that a job in another pipeline started. GitLab also calls it a downstream pipeline.",
      "git.ci.jobs()"
    ),
    c(
      ".gitignore",
      "A plain file listing the files Git should never track, such as temporary files, large data and anything private.",
      "git.ignore()"
    ),
    c(
      "token",
      "A password-like code that lets easygit act for you on GitHub or GitLab. Treat it like a password: easygit stores it in your system's credential manager and never prints it.",
      "git.auth()"
    ),
    c(
      "secret",
      "A password, access token or private key. Git remembers everything it saves, so a secret that is committed stays in the history even after you delete it, and once it is pushed anyone who can see the project can read it. easygit scans what you are about to commit and stops if it finds one. Keep real values in your .Renviron file and look them up with Sys.getenv().",
      "git.commit()"
    ),
    c(
      "SSH key",
      "A pair of files that let you sign in to a server without a token: a private key that stays on your computer and a public key you register with the server.",
      "git.ssh_key_new()"
    )
  )
  tibble::tibble(
    term = vapply(rows, `[[`, character(1), 1),
    meaning = vapply(rows, `[[`, character(1), 2),
    command = vapply(rows, `[[`, character(1), 3)
  )
}
