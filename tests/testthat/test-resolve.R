# A merge of "feature" into main that clashes in two places (lines 3 and 18) and
# also has a change on each side that does not clash (line 10 on feature, line 12
# on main). Left stopped on the conflict, on main.
local_clash <- function(env = parent.frame()) {
  repo <- local_repo(env = env)
  base <- paste("line", 1:20)
  write_file(repo, "data.txt", base)
  quiet(git.commit("Base", repo = repo))
  quiet(git.branch_new("feature", repo = repo))
  theirs <- base
  theirs[c(3, 10, 18)] <- c("feature three", "feature ten", "feature eighteen")
  write_file(repo, "data.txt", theirs)
  quiet(git.commit("Feature edits", repo = repo))
  quiet(git.switch("main", repo = repo))
  mine <- base
  mine[c(3, 12, 18)] <- c("main three", "main twelve", "main eighteen")
  write_file(repo, "data.txt", mine)
  quiet(git.commit("Main edits", repo = repo))
  quiet_out(quiet(git.merge("feature", repo = repo)))
  repo
}

# Run code and keep everything it printed, every message, and its value.
run_capturing <- function(expr) {
  store <- new.env()
  messages <- testthat::capture_messages(
    assign(
      "output",
      utils::capture.output(assign("value", expr, envir = store)),
      envir = store
    )
  )
  list(
    value = store$value,
    output = paste(store$output, collapse = "\n"),
    messages = paste(messages, collapse = "")
  )
}

lines_of <- function(repo, file = "data.txt") {
  readLines(file.path(repo, file), warn = FALSE)
}

test_that("keep = 'mine' settles every clash with your version and keeps the rest", {
  repo <- local_clash()
  res <- quiet(git.resolve("mine", repo = repo))
  expect_equal(res$file, "data.txt")
  expect_equal(res$action, "mine")
  expect_equal(res$clashes, 2L)
  got <- lines_of(repo)
  expect_equal(got[c(3, 18)], c("main three", "main eighteen"))
  # The other side's change that did not clash comes through as well
  expect_equal(got[10], "feature ten")
  expect_equal(got[12], "main twelve")
  expect_false(any(grepl("<<<<<<<|>>>>>>>", got)))
  expect_equal(nrow(quiet(git.conflicts(repo = repo))), 0)
  expect_true(quiet(git.continue(repo = repo)))
})

test_that("keep = 'theirs' and keep = 'both' take the other side or both", {
  repo <- local_clash()
  quiet(git.resolve("theirs", repo = repo))
  expect_equal(lines_of(repo)[c(3, 18)], c("feature three", "feature eighteen"))

  repo <- local_clash()
  quiet(git.resolve("both", repo = repo))
  got <- lines_of(repo)
  expect_equal(got[3:4], c("main three", "feature three"))
  expect_length(got, 22)
})

test_that("asked, it shows each clash and applies the answers one by one", {
  repo <- local_clash()
  local_answers("1", "2") # mine for the first clash, theirs for the second
  got <- run_capturing(git.resolve(repo = repo))
  out <- got$output
  res <- got$value
  msgs <- got$messages
  expect_match(out, "clash 1 of 2")
  expect_match(out, "clash 2 of 2")
  expect_match(out, "main three")
  expect_match(out, "feature three")
  expect_equal(res$action, "mixed")
  expect_equal(lines_of(repo)[c(3, 18)], c("main three", "feature eighteen"))
  expect_match(msgs, "git.continue")
})

test_that("skipping leaves the file in conflict, and cancelling says what stays", {
  repo <- local_clash()
  local_answers("6")
  res <- quiet_out(quiet(git.resolve(repo = repo)))
  expect_equal(res$action, "skipped")
  expect_equal(quiet(git.conflicts(repo = repo))$our, "data.txt")

  local_answers("1", "")
  err <- expect_error(quiet_out(quiet(git.resolve(repo = repo))), "Canceled")
  expect_match(conditionMessage(err), "already settled stay settled")
  # Nothing was half written
  expect_true(any(grepl("<<<<<<<", lines_of(repo))))
})

test_that("choosing to edit by hand keeps earlier answers and checks the result", {
  repo <- local_clash()
  testthat::local_mocked_bindings(
    open_in_editor = function(path) {
      got <- readLines(path, warn = FALSE)
      # The first clash was already settled before the editor opened
      expect_equal(got[3], "main three")
      writeLines(sub("^<<<<<<<.*$|^=======$|^>>>>>>>.*$", "", got), path)
      invisible(NULL)
    }
  )
  local_answers("1", "5", "") # mine, then edit myself, then Enter
  res <- quiet_out(quiet(git.resolve(repo = repo)))
  expect_equal(res$action, "edited")
  expect_equal(nrow(quiet(git.conflicts(repo = repo))), 0)

  # Markers left behind: the file stays in conflict
  repo <- local_clash()
  testthat::local_mocked_bindings(open_in_editor = function(path) NULL)
  local_answers("5", "", "s") # edit, saved nothing, then leave it
  got <- run_capturing(git.resolve(repo = repo))
  expect_equal(got$value$action, "skipped")
  expect_match(got$messages, "still has 2 clashes")
  expect_equal(nrow(quiet(git.conflicts(repo = repo))), 1)
})

test_that("making both sides identical in the editor settles the clash", {
  repo <- local_clash()
  testthat::local_mocked_bindings(
    open_in_editor = function(path) {
      got <- readLines(path, warn = FALSE)
      got <- sub("^main (three|eighteen)$", "same \\1", got)
      got <- sub("^feature (three|eighteen)$", "same \\1", got)
      writeLines(got, path) # the marker lines are still there
    }
  )
  local_answers("5", "")
  got <- run_capturing(git.resolve(repo = repo))
  expect_equal(got$value$action, "edited")
  expect_match(got$messages, "read the same on both sides")
  lines <- lines_of(repo)
  expect_equal(lines[c(3, 18)], c("same three", "same eighteen"))
  expect_false(any(grepl("<<<<<<<|=======|>>>>>>>", lines)))
  expect_equal(nrow(quiet(git.conflicts(repo = repo))), 0)
})

test_that("the other side is named by its branch, not by a commit id", {
  repo <- local_clash()
  withr::local_options(easygit.interactive = FALSE)
  html <- paste(
    readLines(quiet(git.conflict_view(repo = repo)), warn = FALSE),
    collapse = "\n"
  )
  expect_match(html, "Theirs (feature)", fixed = TRUE)
  expect_false(grepl("[0-9a-f]{40}", html))
  expect_equal(side_label(strrep("a", 40), "feature"), "feature")
  expect_equal(side_label("HEAD", "main"), "main")
  expect_equal(side_label("origin/main", "x"), "origin/main")
})

test_that("whole_file takes the entire file from one side, after asking", {
  repo <- local_clash()
  withr::local_options(easygit.interactive = FALSE)
  expect_error(
    git.resolve("theirs", whole_file = TRUE, repo = repo),
    "needs a human"
  )
  expect_error(git.resolve("both", whole_file = TRUE, repo = repo), "needs")
  quiet(git.resolve("theirs", whole_file = TRUE, confirm = FALSE, repo = repo))
  got <- lines_of(repo)
  expect_equal(
    got[c(3, 10, 18)],
    c("feature three", "feature ten", "feature eighteen")
  )
  # Main's own change to line 12 went with the rest of main's version
  expect_equal(got[12], "line 12")
})

test_that("a file deleted on one side asks which version stays", {
  repo <- local_repo()
  write_file(repo, "gone.txt", c("a", "b"))
  quiet(git.commit("Add", repo = repo))
  quiet(git.branch_new("feature", repo = repo))
  write_file(repo, "gone.txt", c("a", "changed"))
  quiet(git.commit("Edit", repo = repo))
  quiet(git.switch("main", repo = repo))
  quiet(gert::git_rm("gone.txt", repo = repo))
  unlink(file.path(repo, "gone.txt"))
  quiet(git.commit("Delete", repo = repo))
  quiet_out(quiet(git.merge("feature", repo = repo)))
  expect_equal(nrow(quiet(git.conflicts(repo = repo))), 1)

  # Mine is the deletion
  quiet(git.resolve("mine", repo = repo))
  expect_false(file.exists(file.path(repo, "gone.txt")))
  expect_equal(nrow(quiet(git.conflicts(repo = repo))), 0)
  quiet(git.abort(confirm = FALSE, repo = repo))

  quiet_out(quiet(git.merge("feature", repo = repo)))
  quiet(git.resolve("theirs", repo = repo))
  expect_equal(lines_of(repo, "gone.txt"), c("a", "changed"))

  # Asked: the question names the situation
  quiet(git.abort(confirm = FALSE, repo = repo))
  quiet_out(quiet(git.merge("feature", repo = repo)))
  local_answers("2")
  got <- run_capturing(git.resolve(repo = repo))
  expect_match(got$messages, "You deleted it")
  expect_equal(lines_of(repo, "gone.txt"), c("a", "changed"))
})

test_that("in a rebase, mine is still your own work", {
  d <- local_diverged(conflict = TRUE)
  quiet_out(quiet(git.pull(rebase = TRUE, confirm = FALSE, repo = d$repo)))
  expect_equal(nrow(quiet(git.conflicts(repo = d$repo))), 1)
  quiet(git.resolve("mine", repo = d$repo))
  expect_equal(lines_of(d$repo, "README.md"), "my version")
  expect_true(quiet_out(quiet(git.continue(repo = d$repo))))

  d <- local_diverged(conflict = TRUE)
  quiet_out(quiet(git.pull(rebase = TRUE, confirm = FALSE, repo = d$repo)))
  quiet(git.resolve(
    "theirs",
    whole_file = TRUE,
    confirm = FALSE,
    repo = d$repo
  ))
  expect_equal(lines_of(d$repo, "README.md"), "their version")
})

test_that("continue = TRUE finishes the merge once everything is settled", {
  repo <- local_clash()
  msgs <- all_messages(quiet_out(git.resolve(
    "both",
    continue = TRUE,
    repo = repo
  )))
  expect_match(msgs, "Merge finished")
  expect_true(is.na(operation_in_progress(repo)))
})

test_that("it refuses sensibly: no conflicts, unknown files, nobody to ask", {
  repo <- local_repo()
  expect_match(all_messages(git.resolve(repo = repo)), "No conflicts")

  repo <- local_clash()
  expect_error(
    git.resolve("mine", files = "nope.txt", repo = repo),
    "not in conflict"
  )
  withr::local_options(easygit.interactive = FALSE)
  err <- expect_error(git.resolve(repo = repo), "Nobody is here")
  expect_match(conditionMessage(err), "git.resolve")
  expect_error(git.resolve("ours", repo = repo), "must be one of")
})

test_that("rewriting a file keeps Windows line endings and the final newline", {
  text <- c(
    "top\r",
    "<<<<<<< HEAD\r",
    "mine\r",
    "=======\r",
    "theirs\r",
    ">>>>>>> feature\r",
    "bottom\r"
  )
  parts <- conflict_parts(text, swap = FALSE)
  expect_length(parts, 3)
  expect_equal(parts[[2]]$mine, "mine\r")
  expect_equal(parts[[2]]$theirs, "theirs\r")

  path <- withr::local_tempfile(fileext = ".txt")
  write_resolved(path, parts, "both", list(final_newline = TRUE))
  expect_equal(
    rawToChar(readBin(path, "raw", file.size(path))),
    "top\r\nmine\r\ntheirs\r\nbottom\r\n"
  )
  # An unanswered clash is written back exactly as it was
  write_resolved(path, parts, NA_character_, list(final_newline = FALSE))
  expect_equal(
    rawToChar(readBin(path, "raw", file.size(path))),
    paste(text, collapse = "\n")
  )
})

test_that("git.conflict_view() writes a read-only side-by-side page", {
  repo <- local_clash()
  withr::local_options(easygit.interactive = FALSE)
  path <- quiet(git.conflict_view(repo = repo))
  html <- paste(readLines(path, warn = FALSE), collapse = "\n")
  expect_match(html, "Clash 1 of 2")
  expect_match(html, "Clash 2 of 2")
  expect_match(html, "<th scope='col' class='mine'>Mine", fixed = TRUE)
  expect_match(html, "main three")
  expect_match(html, "feature three")
  expect_match(html, "lang='en'", fixed = TRUE)
  # Looking changes nothing
  expect_equal(nrow(quiet(git.conflicts(repo = repo))), 1)
  expect_true(any(grepl("<<<<<<<", lines_of(repo))))
})

test_that("the view escapes file text, and opens when asked in a session", {
  repo <- local_repo()
  write_file(repo, "page.html", "<p>one</p>")
  quiet(git.commit("Base", repo = repo))
  quiet(git.branch_new("feature", repo = repo))
  write_file(repo, "page.html", "<b>feature & co</b>")
  quiet(git.commit("Feature", repo = repo))
  quiet(git.switch("main", repo = repo))
  write_file(repo, "page.html", "<i>main</i>")
  quiet(git.commit("Main", repo = repo))
  quiet_out(quiet(git.merge("feature", repo = repo)))

  seen <- new.env()
  testthat::local_mocked_bindings(
    show_page = function(path) assign("opened", path, envir = seen)
  )
  withr::local_options(easygit.interactive = TRUE)
  path <- quiet(git.conflict_view(repo = repo))
  expect_equal(seen$opened, path)
  html <- paste(readLines(path, warn = FALSE), collapse = "\n")
  expect_match(html, "&lt;b&gt;feature &amp; co&lt;/b&gt;", fixed = TRUE)
  expect_false(grepl("<b>feature", html, fixed = TRUE))

  rm("opened", envir = seen)
  quiet(git.conflict_view(open = FALSE, repo = repo))
  expect_false(exists("opened", envir = seen))

  # git.resolve(view = TRUE) opens it too
  local_answers("6")
  quiet_out(quiet(git.resolve(view = TRUE, repo = repo)))
  expect_true(exists("opened", envir = seen))
})

test_that("a deleted file gets a note in the view instead of a table", {
  repo <- local_repo()
  write_file(repo, "gone.txt", c("a", "b"))
  quiet(git.commit("Add", repo = repo))
  quiet(git.branch_new("feature", repo = repo))
  write_file(repo, "gone.txt", c("a", "changed"))
  quiet(git.commit("Edit", repo = repo))
  quiet(git.switch("main", repo = repo))
  quiet(gert::git_rm("gone.txt", repo = repo))
  unlink(file.path(repo, "gone.txt"))
  quiet(git.commit("Delete", repo = repo))
  quiet_out(quiet(git.merge("feature", repo = repo)))
  withr::local_options(easygit.interactive = FALSE)
  html <- paste(
    readLines(quiet(git.conflict_view(repo = repo)), warn = FALSE),
    collapse = "\n"
  )
  expect_match(html, "You deleted this file")
  expect_no_match(html, "<table>")
})

test_that("typing the text yourself replaces that spot and nothing else", {
  repo <- local_clash()
  # clash 1: type two lines, clash 2: keep theirs
  local_answers("4", "typed one", "typed two", "", "2")
  got <- run_capturing(git.resolve(repo = repo))
  expect_equal(got$value$action, "mixed")
  expect_match(got$output, "clash 2 of 2")
  lines <- lines_of(repo)
  expect_equal(lines[3:4], c("typed one", "typed two"))
  expect_equal(lines[[19]], "feature eighteen")
  expect_equal(lines[[11]], "feature ten") # the other side's quiet change stays
  expect_false(any(grepl("<<<<<<<|=======|>>>>>>>", lines)))
  expect_equal(nrow(quiet(git.conflicts(repo = repo))), 0)
})

test_that("typing nothing asks the question again", {
  repo <- local_clash()
  local_answers("4", "", "1", "4", "only line", "")
  got <- run_capturing(git.resolve(repo = repo))
  expect_match(got$messages, "Nothing typed")
  expect_equal(lines_of(repo)[[3]], "main three")
  expect_equal(lines_of(repo)[[18]], "only line")
})

test_that("typing text for every clash reports typed, and keeps Windows line endings", {
  repo <- local_clash()
  path <- file.path(repo, "data.txt")
  txt <- readLines(path, warn = FALSE)
  writeBin(charToRaw(paste0(paste(txt, collapse = "\r\n"), "\r\n")), path)
  local_answers("4", "caf\u00e9", "", "4", "next", "")
  got <- run_capturing(git.resolve(repo = repo))
  expect_equal(got$value$action, "typed")
  bytes <- rawToChar(readBin(path, "raw", file.size(path)))
  expect_match(bytes, "caf\u00e9\r\n", fixed = TRUE)
  expect_match(bytes, "next\r\n", fixed = TRUE)
  expect_false(grepl("[^\r]\n", bytes))
})

test_that("git.continue() reports a rebase step that fails for another reason", {
  repo <- local_repo()
  empty <- tibble::tibble()
  testthat::local_mocked_bindings(
    operation_in_progress = function(root) "rebase",
    conflict_table = function(root) empty,
    files_with_markers = function(root) character(),
    git_cli = function(...) {
      list(status = 1L, stdout = "", stderr = "fatal: cannot continue")
    }
  )
  expect_error(quiet(git.continue(repo = repo)), "cannot continue")
})

test_that("git.continue() stops again when the next rebase step has conflicts too", {
  repo <- local_repo()
  calls <- new.env()
  calls$n <- 0
  testthat::local_mocked_bindings(
    operation_in_progress = function(root) "rebase",
    conflict_table = function(root) {
      calls$n <- calls$n + 1
      if (calls$n == 1) tibble::tibble() else tibble::tibble(file = "a.R")
    },
    files_with_markers = function(root) character(),
    git_cli = function(...) list(status = 1L, stdout = "", stderr = ""),
    report_conflicts = function(...) invisible()
  )
  msgs <- all_messages({
    res <- git.continue(repo = repo)
  })
  expect_false(res)
  expect_match(msgs, "next one has conflicts too")
})

test_that("files_with_markers() skips files that are gone or too big to read", {
  repo <- local_repo()
  write_file(repo, "gone.R", "x")
  big <- file.path(repo, "big.txt")
  writeLines(strrep("a", 1000), big)
  con <- file(big, "ab")
  for (i in seq_len(2100)) {
    writeLines(strrep("b", 1000), con)
  }
  close(con)
  quiet(git.stage(c("gone.R", "big.txt"), repo = repo))
  unlink(file.path(repo, "gone.R"))
  expect_gt(file.size(big), 2e6)
  expect_equal(files_with_markers(repo), character())
})

test_that("merge_message() uses Git's own text, or a plain 'Merge'", {
  repo <- local_repo()
  expect_true(is.na(other_side_name(repo)))
  expect_equal(merge_message(repo), "Merge")
  writeLines(
    c("Merge branch 'topic'", "", "details"),
    file.path(git_dir(repo), "MERGE_MSG")
  )
  expect_equal(merge_message(repo), "Merge branch 'topic'")
})

test_that("git.resolve() refuses a file that is not in conflict", {
  repo <- local_clash()
  expect_error(
    quiet(git.resolve("mine", files = "other.txt", repo = repo)),
    "not in conflict"
  )
})

test_that("a file whose markers were already removed is marked as settled", {
  repo <- local_clash()
  write_file(repo, "data.txt", "all settled by hand")
  res <- run_capturing(git.resolve("mine", repo = repo))
  expect_match(res$messages, "no conflict markers left")
  expect_equal(res$value$action, "edited")
})

test_that("a file the person skips is left alone", {
  repo <- local_clash()
  testthat::local_mocked_bindings(
    is_binary_file = function(path) TRUE,
    ask_side = function(path, has, keep) NA_character_
  )
  res <- quiet(git.resolve("both", repo = repo))
  expect_equal(res$action, "skipped")
  expect_equal(nrow(quiet(git.conflicts(repo = repo))), 1)
})

test_that("ask_side() explains each kind of one-sided conflict", {
  pick <- function(n) {
    testthat::local_mocked_bindings(
      choose_option = function(...) n,
      .env = parent.frame()
    )
  }
  pick(3L)
  expect_true(is.na(quiet(ask_side(
    "a.R",
    c(mine = FALSE, theirs = TRUE),
    "ask"
  ))))
  expect_match(
    all_messages(ask_side("a.R", c(mine = FALSE, theirs = TRUE), "ask")),
    "You deleted it"
  )
  expect_match(
    all_messages(ask_side("a.R", c(mine = TRUE, theirs = FALSE), "ask")),
    "The other side deleted it"
  )
  expect_match(
    all_messages(ask_side("a.png", c(mine = TRUE, theirs = TRUE), "both")),
    "cannot hold both versions"
  )
  pick(2L)
  expect_equal(
    quiet(ask_side("a.R", c(mine = TRUE, theirs = TRUE), "ask")),
    "theirs"
  )
})

test_that("an editor is chosen by where the session runs", {
  rec <- new.env()
  testthat::local_mocked_bindings(
    file.edit = function(file, ...) {
      rec$edited <- file
    },
    .package = "utils"
  )
  if (requireNamespace("rstudioapi", quietly = TRUE)) {
    testthat::local_mocked_bindings(
      isAvailable = function(...) FALSE,
      .package = "rstudioapi"
    )
  }
  open_in_editor("notes.txt")
  expect_equal(rec$edited, "notes.txt")

  skip_if_not_installed("rstudioapi")
  testthat::local_mocked_bindings(
    isAvailable = function(...) TRUE,
    navigateToFile = function(file, ...) {
      rec$navigated <- file
    },
    .package = "rstudioapi"
  )
  open_in_editor("notes.txt")
  expect_equal(rec$navigated, "notes.txt")
})

test_that("show_page() uses the viewer when there is one, and a browser otherwise", {
  seen <- new.env()
  withr::local_options(
    viewer = function(path) {
      seen$viewer <- path
    }
  )
  show_page("page.html")
  expect_equal(seen$viewer, "page.html")

  withr::local_options(viewer = NULL)
  testthat::local_mocked_bindings(
    browseURL = function(url, ...) {
      seen$browser <- url
    },
    .package = "utils"
  )
  show_page("page.html")
  expect_equal(seen$browser, "page.html")
})

test_that("a conflict that is never closed is treated as plain text", {
  parts <- conflict_parts(c("a", "<<<<<<< HEAD", "x", "=======", "y"), FALSE)
  expect_false(any(vapply(parts, \(p) !is.null(p$mine), logical(1))))
})

test_that("both sides are shown, with a note when one side removed the lines", {
  out <- paste(
    utils::capture.output(show_version("Mine", "main", character())),
    collapse = "\n"
  )
  expect_match(out, "this side removed these lines")
  out <- paste(
    utils::capture.output(show_version("Mine", "main", paste("line", 1:20))),
    collapse = "\n"
  )
  expect_match(out, "and 8 more lines")
})

test_that("typed lines keep a Windows line ending when the file had one", {
  expect_equal(typed_lines("a", "a\r"), "a\r")
  expect_equal(typed_lines("a", "a"), "a")
})

test_that("clash_labels() names the other side, or says 'the other side'", {
  repo <- local_repo()
  testthat::local_mocked_bindings(other_side_name = function(root) {
    NA_character_
  })
  expect_equal(clash_labels(repo, FALSE)$theirs, "the other side")
  expect_equal(
    clash_labels(repo, TRUE)$theirs,
    "the branch you are rebasing onto"
  )
})

test_that("the view explains a file that cannot be compared, and one with no markers left", {
  repo <- local_clash()
  conflicts <- conflict_table(repo)
  labels <- list(mine = "main", theirs = "feature")
  gone <- conflicts
  gone$their[1] <- NA
  expect_match(
    view_section(repo, "data.txt", gone, FALSE, labels),
    "other side deleted this file"
  )
  gone <- conflicts
  gone$our[1] <- NA
  expect_match(
    view_section(repo, "data.txt", gone, FALSE, labels),
    "You deleted this file"
  )
  testthat::local_mocked_bindings(is_binary_file = function(path) TRUE)
  expect_match(
    view_section(repo, "data.txt", conflicts, FALSE, labels),
    "not a text file"
  )
  testthat::local_mocked_bindings(is_binary_file = function(path) FALSE)
  write_file(repo, "data.txt", "settled by hand")
  expect_match(
    view_section(repo, "data.txt", conflicts, FALSE, labels),
    "No conflict markers are left"
  )
})

test_that("a clash where both sides are empty still draws a row", {
  p <- list(
    mine = character(),
    theirs = character(),
    mine_label = "",
    theirs_label = ""
  )
  html <- view_clash(
    p,
    1,
    1,
    character(),
    character(),
    list(mine = "a", theirs = "b")
  )
  expect_match(
    html,
    "<td class='mine'></td><td class='theirs'></td>",
    fixed = TRUE
  )
})

test_that("git.conflict_view() says so when there is nothing to show", {
  repo <- local_repo()
  expect_match(
    all_messages({
      res <- git.conflict_view(repo = repo)
    }),
    "No conflicts to show"
  )
  expect_null(res)
})
