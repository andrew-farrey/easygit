#' Settle merge conflicts by choosing a side
#'
#' When [git.merge()], [git.pull()] or [git.rebase()] stops on a conflict,
#' `git.resolve()` walks you through it. For every spot where the two sides
#' clash it shows both versions and asks what to keep:
#'
#' ```
#' -- conflict.txt: clash 1 of 2 (lines 4 to 8) --
#'   Mine (conflict-b):
#'     | version B
#'   Theirs (origin/main):
#'     | version A
#'
#'   1: Keep mine
#'   2: Keep theirs
#'   3: Keep both (mine first)
#'   4: Type the text for this spot myself
#'   5: Edit the file myself (both versions are written into it)
#'   6: Skip this file for now
#' ```
#'
#' *Mine* always means your own work and *theirs* the work you are bringing in,
#' for a merge and for a rebase alike (Git itself swaps the two words during a
#' rebase; easygit does not).
#'
#' Everything outside a clash is already combined and is left alone, so keeping
#' "mine" for a clash does **not** throw away the other side's changes
#' elsewhere in the file. To take a whole file from one side instead, use
#' `whole_file = TRUE`.
#'
#' @section Typing the text yourself:
#' Choosing "Type the text for this spot myself" lets you write what the spot
#' should say without ever seeing a marker line. easygit asks for the text at
#' the console, one line at a time, and an empty line ends it. Whatever you type
#' replaces both versions at that spot, and only that spot: the other clashes
#' still get their own question. If you type nothing, nothing changes and you
#' are asked again.
#'
#' @section Editing by hand:
#' Choosing "Edit the file myself" opens the file with both versions written
#' into it between three *marker lines*: one starting `<<<<<<<`, a divider of
#' `=======`, and one starting `>>>>>>>`. Keep the text you want and delete
#' everything else, markers included. If you make the two versions read the
#' same, easygit removes the markers for you; if any marker lines are left
#' otherwise, it tells you which line to look at.
#'
#' @section Seeing the clashes first:
#' `git.conflict_view()` writes a read-only page that lays each clash out side
#' by side, mine on the left and theirs on the right, with a few lines of
#' context around it, and shows it in the RStudio Viewer pane (or your web
#' browser elsewhere). The clashes are numbered the way `git.resolve()` numbers
#' them, so you can read there and answer in the console. It changes nothing.
#' `git.resolve(view = TRUE)` opens it for you.
#'
#' @section Without questions:
#' Give `keep` to settle every clash the same way, which also works in scripts:
#'
#' * `git.resolve("mine")` keeps your version of every clash.
#' * `git.resolve("theirs")` keeps the other side's.
#' * `git.resolve("both")` keeps both, yours first.
#'
#' Name files in `files` to leave the others for later.
#'
#' @section Deleted files:
#' When one side deleted a file that the other side changed, there are no
#' clashing lines to compare. `git.resolve()` asks whether to keep the file or
#' let it go (`"mine"` and `"theirs"` mean whichever side you pick, deleted or
#' not). Binary files are treated the same way: you pick a whole version.
#'
#' @section Finishing:
#' Once every file is settled, `git.resolve()` stages them and says so. Finish
#' with [git.continue()] (or pass `continue = TRUE`), or go back to how things
#' were with [git.abort()].
#'
#' @param keep `"ask"` (the default) asks about each clash. `"mine"`,
#'   `"theirs"` or `"both"` settle every clash that way without asking.
#' @param files Which conflicted files to settle, as shown by [git.conflicts()].
#'   `NULL` means all of them.
#' @param whole_file With `keep = "mine"` or `"theirs"`, take the entire file
#'   from that side, discarding the other side's changes to it as well as the
#'   clashes. easygit asks first.
#' @param view Open [git.conflict_view()] first, so you can read the clashes side
#'   by side in the Viewer pane while you answer.
#' @param continue Run [git.continue()] straight away when every conflict is
#'   settled.
#' @param open Show the page now. `FALSE` only writes it and returns its path.
#' @param confirm Set to `FALSE` to skip the confirmation question that
#'   `whole_file = TRUE` asks (scripts).
#' @param repo Path to the repository.
#'
#' @return `git.resolve()` invisibly returns a tibble with one row per file: `file`, `action` (`"mine"`,
#'   `"theirs"`, `"both"`, `"mixed"`, `"typed"`, `"edited"` or `"skipped"`) and `clashes`
#'   (how many clashing spots it had). `git.conflict_view()` invisibly returns
#'   the path of the page it wrote.
#' @family branching
#' @seealso [git.conflicts()] to list the files, [git.continue()] and
#'   [git.abort()] to finish or abandon.
#' @export
#' @examples
#' repo <- git.sandbox()
#' git.branch_new("feature", repo = repo)
#' writeLines("feature version", file.path(repo, "README.md"))
#' git.commit("Feature edit", repo = repo)
#' git.switch("main", repo = repo)
#' writeLines("main version", file.path(repo, "README.md"))
#' git.commit("Main edit", repo = repo)
#' git.merge("feature", repo = repo) # stops on the conflict
#' git.resolve("theirs", repo = repo) # keep the feature branch's line
#' git.continue(repo = repo)
git.resolve <- function(
  keep = c("ask", "mine", "theirs", "both"),
  files = NULL,
  whole_file = FALSE,
  view = FALSE,
  continue = FALSE,
  confirm = TRUE,
  repo = "."
) {
  keep <- rlang::arg_match(keep)
  root <- repo_root(repo)
  conflicts <- conflict_table(root)
  if (nrow(conflicts) == 0) {
    cli::cli_alert_success("No conflicts to settle.")
    return(invisible(resolution_table()))
  }
  if (keep == "ask" && !is_interactive()) {
    cli::cli_abort(c(
      "Nobody is here to answer the questions.",
      "i" = "Say what to keep: {.code git.resolve(\"mine\")}, {.code git.resolve(\"theirs\")} or {.code git.resolve(\"both\")}."
    ))
  }
  if (whole_file && !keep %in% c("mine", "theirs")) {
    cli::cli_abort(
      "{.code whole_file = TRUE} needs {.code keep = \"mine\"} or {.code keep = \"theirs\"}."
    )
  }
  paths <- conflict_paths(conflicts)
  if (!is.null(files)) {
    files <- rel_to_root(files, root)
    unknown <- setdiff(files, paths)
    if (length(unknown)) {
      cli::cli_abort(c(
        "{length(unknown)} of those {?is/are} not in conflict: {.file {unknown}}.",
        "i" = "The conflicted files are listed by {.code git.conflicts()}."
      ))
    }
    paths <- files
  }
  swap <- identical(operation_in_progress(root), "rebase")
  if (whole_file) {
    confirm_action(
      what = paste0(
        "keep only ",
        keep,
        " version of ",
        length(paths),
        " file",
        if (length(paths) != 1) "s",
        ", dropping the other side's changes to ",
        if (length(paths) == 1) "it" else "them"
      ),
      details = paths,
      confirm = confirm
    )
  }

  if (view) {
    git.conflict_view(files = paths, repo = root)
  } else if (keep == "ask") {
    cli::cli_alert_info(
      "Tip: {.code git.conflict_view()} shows every clash side by side in the Viewer pane."
    )
  }
  rows <- lapply(paths, \(path) {
    i <- match(path, conflict_paths(conflicts))
    has <- c(
      mine = !is.na(if (swap) conflicts$their[i] else conflicts$our[i]),
      theirs = !is.na(if (swap) conflicts$our[i] else conflicts$their[i])
    )
    resolve_one(root, path, has, keep, whole_file, swap)
  })
  out <- resolution_table(rows)

  left <- conflict_paths(conflict_table(root))
  settled <- out$action != "skipped"
  if (any(settled)) {
    cli::cli_alert_success(
      "Settled {sum(settled)} file{?s} and staged {?it/them}."
    )
  }
  if (length(left)) {
    cli::cli_alert_info(
      "{length(left)} file{?s} still in conflict: {.file {left}}. Run {.code git.resolve()} again when you are ready."
    )
    return(invisible(out))
  }
  if (continue) {
    git.continue(repo = root)
  } else {
    cli::cli_alert_info(
      "Every conflict is settled. Run {.code git.continue()} to finish, or {.code git.abort()} to go back."
    )
  }
  invisible(out)
}

resolution_table <- function(rows = list()) {
  tibble::tibble(
    file = vapply(rows, \(r) r$file, character(1)),
    action = vapply(rows, \(r) r$action, character(1)),
    clashes = vapply(rows, \(r) r$clashes, integer(1))
  )
}

outcome <- function(file, action, n = 0L) {
  list(file = file, action = action, clashes = as.integer(n))
}

# Settle one conflicted file. `has` says which sides still have the file.
resolve_one <- function(root, path, has, keep, whole_file, swap) {
  full <- file.path(root, path)
  one_side <- !all(has) || whole_file || is_binary_file(full)
  if (one_side) {
    side <- if (keep %in% c("mine", "theirs")) {
      keep
    } else {
      ask_side(path, has, keep)
    }
    if (is.na(side)) {
      return(outcome(path, "skipped"))
    }
    take_side(root, path, side, has[[side]], swap)
    cli::cli_alert_success("{.file {path}}: kept {side} version.")
    return(outcome(path, side))
  }

  lines <- read_lines_raw(full)
  parts <- conflict_parts(lines$text, swap)
  n <- sum(vapply(parts, \(p) !is.null(p$mine), logical(1)))
  if (n == 0) {
    git_cli(c("add", "--", path), root)
    cli::cli_alert_success(
      "{.file {path}} has no conflict markers left, so it is marked as settled."
    )
    return(outcome(path, "edited"))
  }

  choices <- rep(NA_character_, n)
  typed <- list()
  labels <- clash_labels(root, swap)
  if (keep == "ask") {
    k <- 0L
    for (j in seq_along(parts)) {
      if (is.null(parts[[j]]$mine)) {
        next
      }
      k <- k + 1L
      show_clash(path, parts[[j]], k, n, labels)
      repeat {
        pick <- choose_option(
          "What should this spot say?",
          c(
            "Keep mine",
            "Keep theirs",
            "Keep both (mine first)",
            "Type the text for this spot myself",
            "Edit the file myself (both versions are written into it)",
            "Skip this file for now"
          ),
          canceled = "Canceled. Files you already settled stay settled; the rest are untouched."
        )
        if (pick == 6L) {
          return(outcome(path, "skipped", n))
        }
        if (pick == 5L) {
          write_resolved(full, parts, choices, lines, typed)
          return(edit_by_hand(root, path, n, swap))
        }
        if (pick == 4L) {
          text <- read_typed_text()
          if (!length(text)) {
            cli::cli_alert_info("Nothing typed, so this spot is unchanged.")
            next
          }
          typed[[as.character(k)]] <- text
          choices[k] <- "typed"
        } else {
          choices[k] <- c("mine", "theirs", "both")[pick]
        }
        break
      }
    }
  } else {
    choices[] <- keep
  }
  write_resolved(full, parts, choices, lines, typed)
  git_cli(c("add", "--", path), root)
  action <- if (length(unique(choices)) == 1) choices[1] else "mixed"
  cli::cli_alert_success(
    "{.file {path}}: {n} clash{?es} settled ({action})."
  )
  outcome(path, action, n)
}

# One question for a file with no clashing lines to compare (a deletion, or a
# binary file). NA means "not now".
ask_side <- function(path, has, keep) {
  if (keep == "both") {
    cli::cli_alert_warning(
      "{.file {path}} cannot hold both versions. Pick one."
    )
  }
  note <- if (!has[["mine"]]) {
    "You deleted it, and the other side changed it."
  } else if (!has[["theirs"]]) {
    "The other side deleted it, and you changed it."
  } else {
    "It is not a text file, so the two versions cannot be mixed."
  }
  cli::cli_alert_info("{.file {path}}: {note}")
  pick <- choose_option(
    "Which should stay?",
    c(
      paste0("Mine", if (!has[["mine"]]) " (deleted)"),
      paste0("Theirs", if (!has[["theirs"]]) " (deleted)"),
      "Skip this file for now"
    ),
    canceled = "Canceled. Files you already settled stay settled; the rest are untouched."
  )
  c("mine", "theirs", NA_character_)[pick]
}

# Put the whole file in one side's state and mark it settled. During a rebase
# Git's "ours" is the branch being rebased onto, so the words trade places.
take_side <- function(root, path, side, present, swap) {
  git_side <- if ((side == "mine") != swap) "--ours" else "--theirs"
  if (present) {
    git_cli(c("checkout", git_side, "--", path), root)
    git_cli(c("add", "--", path), root)
  } else {
    git_cli(c("rm", "-q", "--", path), root)
  }
}

# Read replacement text from the console, one line at a time, until an empty
# line. A character(0) result means nothing was typed.
read_typed_text <- function() {
  cli::cli_alert_info(
    "Type what this spot should say, one line at a time. An empty line ends it."
  )
  typed <- character()
  repeat {
    line <- read_answer("| ")
    if (!nzchar(trimws(line))) {
      return(typed)
    }
    typed <- c(typed, line)
  }
}

# Let the person fix the file in their editor, then check it. A clash whose two
# sides they have made identical needs no decision, so its marker lines are
# removed for them.
edit_by_hand <- function(root, path, n, swap) {
  full <- file.path(root, path)
  open_in_editor(full)
  open_mark <- strrep("<", 7)
  sep_mark <- strrep("=", 7)
  close_mark <- strrep(">", 7)
  cli::cli_alert_info(
    "Git wrote both versions into {.file {path}}, with marker lines around them:"
  )
  cli::cat_line(
    "    ",
    open_mark,
    "  <- the start; your version follows"
  )
  cli::cat_line("    (your version)")
  cli::cat_line("    ", sep_mark, "  <- the divider")
  cli::cat_line("    (their version)")
  cli::cat_line(
    "    ",
    close_mark,
    "  <- the end"
  )
  cli::cli_bullets(c(
    "i" = "Keep the text you want and delete everything else, including those three marker lines. Then save the file.",
    "i" = "Prefer not to touch markers? Type {.code s} below and run {.code git.resolve()} again."
  ))
  repeat {
    ans <- tolower(trimws(read_answer(
      "Press Enter once it is saved (or type s to leave it for now): "
    )))
    if (identical(ans, "s")) {
      cli::cli_alert_info("{.file {path}} is left in conflict for now.")
      return(outcome(path, "skipped", n))
    }
    lines <- read_lines_raw(full)
    parts <- conflict_parts(lines$text, swap)
    clashes <- Filter(\(p) !is.null(p$mine), parts)
    strip <- \(x) sub("\r$", "", x)
    same <- vapply(
      clashes,
      \(p) identical(strip(p$mine), strip(p$theirs)),
      logical(1)
    )
    if (any(same)) {
      write_resolved(full, parts, ifelse(same, "mine", NA_character_), lines)
      cli::cli_alert_info(
        "{sum(same)} clash{?es} now read{?s/} the same on both sides, so easygit removed the marker lines for you."
      )
    }
    if (all(same)) {
      git_cli(c("add", "--", path), root)
      cli::cli_alert_success("{.file {path}}: settled by hand.")
      return(outcome(path, "edited", n))
    }
    where <- vapply(clashes[!same], \(p) p$first, integer(1))
    cli::cli_alert_warning(
      "{.file {path}} still has {length(where)} clash{?es} with marker lines, starting at line{?s} {where}. Edit and save, then press Enter again."
    )
  }
}

# Thin wrapper so tests do not open an editor. RStudio gets the file in its
# source pane; elsewhere R's own editor opens.
open_in_editor <- function(path) {
  if (
    requireNamespace("rstudioapi", quietly = TRUE) && rstudioapi::isAvailable()
  ) {
    rstudioapi::navigateToFile(path)
  } else {
    utils::file.edit(path)
  }
}

# Git's conflict markers (seven characters; a trailing CR is allowed because
# files with Windows line endings keep it).
marker_start <- "^<{7}( .*)?\r?$"
marker_base <- "^[|]{7}( .*)?\r?$"
marker_sep <- "^={7}\r?$"
marker_end <- "^>{7}( .*)?\r?$"

# Read a file as lines without losing Windows line endings or the final newline,
# so rewriting it changes nothing but the conflicts.
read_lines_raw <- function(path) {
  txt <- rawToChar(readBin(path, "raw", file.size(path)))
  list(
    text = strsplit(txt, "\n", fixed = TRUE, useBytes = TRUE)[[1]],
    final_newline = endsWith(txt, "\n")
  )
}

is_binary_file <- function(path) {
  if (!file.exists(path)) {
    return(FALSE)
  }
  bytes <- readBin(path, "raw", min(file.size(path), 8000))
  any(bytes == as.raw(0))
}

# Split a file into plain stretches and clashes. A plain stretch is
# list(text = lines); a clash has `mine`, `theirs`, labels, and `raw` (the
# lines exactly as they were, markers included).
conflict_parts <- function(lines, swap) {
  parts <- list()
  plain <- character()
  i <- 1L
  while (i <= length(lines)) {
    if (!grepl(marker_start, lines[i])) {
      plain <- c(plain, lines[i])
      i <- i + 1L
      next
    }
    first <- i
    top <- character()
    bottom <- character()
    where <- "top"
    top_label <- trim_marker(lines[i], "<")
    i <- i + 1L
    while (i <= length(lines) && !grepl(marker_end, lines[i])) {
      if (where == "top" && grepl(marker_base, lines[i])) {
        where <- "base"
      } else if (where != "bottom" && grepl(marker_sep, lines[i])) {
        where <- "bottom"
      } else if (where == "top") {
        top <- c(top, lines[i])
      } else if (where == "bottom") {
        bottom <- c(bottom, lines[i])
      }
      i <- i + 1L
    }
    if (i > length(lines)) {
      # Never closed: treat the rest as ordinary text
      plain <- c(plain, lines[first:length(lines)])
      break
    }
    if (length(plain)) {
      parts[[length(parts) + 1L]] <- list(text = plain)
      plain <- character()
    }
    parts[[length(parts) + 1L]] <- list(
      mine = if (swap) bottom else top,
      theirs = if (swap) top else bottom,
      mine_label = if (swap) trim_marker(lines[i], ">") else top_label,
      theirs_label = if (swap) top_label else trim_marker(lines[i], ">"),
      first = first,
      last = i,
      raw = lines[first:i]
    )
    i <- i + 1L
  }
  if (length(plain)) {
    parts[[length(parts) + 1L]] <- list(text = plain)
  }
  parts
}

trim_marker <- function(line, char) {
  trimws(sub(paste0("^", char, "{7}"), "", sub("\r$", "", line)))
}

# Names for the two sides: the marker's own label, except that Git writes HEAD
# for the side you are standing on.
clash_labels <- function(root, rebase) {
  branch <- repo_info(root)$branch
  other <- other_side_name(root)
  list(
    mine = if (is.na(branch)) "your work" else branch,
    theirs = if (rebase) {
      "the branch you are rebasing onto"
    } else if (is.na(other)) {
      "the other side"
    } else {
      other
    }
  )
}

# Git writes HEAD, or a bare commit id, where a person would want a name.
side_label <- function(label, default) {
  if (!nzchar(label) || label == "HEAD" || grepl("^[0-9a-f]{40}$", label)) {
    default
  } else {
    label
  }
}

show_clash <- function(path, part, k, n, labels) {
  mine <- side_label(part$mine_label, labels$mine)
  theirs <- side_label(part$theirs_label, labels$theirs)
  cli::cat_line()
  cli::cat_line(cli::rule(
    left = cli::format_inline(
      "{.file {path}}: clash {k} of {n} (lines {part$first} to {part$last})"
    )
  ))
  show_version("Mine", mine, part$mine)
  show_version("Theirs", theirs, part$theirs)
  cli::cat_line()
}

show_version <- function(who, label, lines) {
  cli::cat_line(cli::style_bold(paste0("  ", who, " (", label, "):")))
  shown <- if (length(lines)) {
    paste0("    | ", sub("\r$", "", utils::head(lines, 12)))
  } else {
    "    (nothing: this side removed these lines)"
  }
  cli::cat_line(shown)
  if (length(lines) > 12) {
    cli::cat_line("    ... and ", length(lines) - 12, " more lines")
  }
}

# Rebuild the file. `choices` has one entry per clash: "mine", "theirs",
# "both", "typed" (the lines in `typed[[k]]`), or NA to leave that clash
# (markers and all) for the person to fix.
write_resolved <- function(path, parts, choices, lines, typed = list()) {
  k <- 0L
  out <- character()
  for (p in parts) {
    if (is.null(p$mine)) {
      out <- c(out, p$text)
      next
    }
    k <- k + 1L
    out <- c(
      out,
      if (is.na(choices[k])) {
        p$raw
      } else {
        switch(
          choices[k],
          mine = p$mine,
          theirs = p$theirs,
          both = c(p$mine, p$theirs),
          typed = typed_lines(typed[[as.character(k)]], p$raw)
        )
      }
    )
  }
  txt <- paste(out, collapse = "\n")
  if (lines$final_newline) {
    txt <- paste0(txt, "\n")
  }
  writeBin(charToRaw(txt), path)
  invisible(path)
}

# Typed text takes the line endings of the clash it replaces, and is stored as
# the same UTF-8 bytes the rest of the file is handled as.
typed_lines <- function(text, raw) {
  text <- enc2utf8(text)
  Encoding(text) <- "unknown"
  if (any(endsWith(raw, "\r"))) paste0(text, "\r") else text
}

#' @rdname git.resolve
#' @export
git.conflict_view <- function(files = NULL, open = TRUE, repo = ".") {
  root <- repo_root(repo)
  conflicts <- conflict_table(root)
  if (nrow(conflicts) == 0) {
    cli::cli_alert_success("No conflicts to show.")
    return(invisible(NULL))
  }
  paths <- conflict_paths(conflicts)
  if (!is.null(files)) {
    paths <- intersect(rel_to_root(files, root), paths)
  }
  swap <- identical(operation_in_progress(root), "rebase")
  labels <- clash_labels(root, swap)
  sections <- vapply(
    paths,
    \(path) view_section(root, path, conflicts, swap, labels),
    character(1)
  )
  page <- view_page(basename(root), sections)
  out <- tempfile("easygit-conflicts-", fileext = ".html")
  writeLines(page, out, useBytes = TRUE)
  if (open && is_interactive()) {
    show_page(out)
  }
  cli::cli_alert_info(
    "Clash view written to {.file {out}}. It is read-only: answer in the console with {.code git.resolve()}."
  )
  invisible(out)
}

# The RStudio Viewer pane only shows pages inside the session's temp folder,
# which is where the page is written; elsewhere a browser opens it.
show_page <- function(path) {
  viewer <- getOption("viewer")
  if (is.function(viewer)) {
    viewer(path)
  } else {
    utils::browseURL(path)
  }
}

html_escape <- function(x) {
  x <- iconv(x, "UTF-8", "UTF-8", sub = "?")
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  gsub(">", "&gt;", x, fixed = TRUE)
}

view_lines <- function(x) {
  x <- sub("\r$", "", x)
  Encoding(x) <- "UTF-8"
  html_escape(x)
}

view_section <- function(root, path, conflicts, swap, labels) {
  head <- paste0("<h2>", html_escape(path), "</h2>")
  full <- file.path(root, path)
  i <- match(path, conflict_paths(conflicts))
  mine_has <- !is.na(if (swap) conflicts$their[i] else conflicts$our[i])
  theirs_has <- !is.na(if (swap) conflicts$our[i] else conflicts$their[i])
  if (!mine_has || !theirs_has || is_binary_file(full)) {
    note <- if (!mine_has) {
      "You deleted this file and the other side changed it."
    } else if (!theirs_has) {
      "The other side deleted this file and you changed it."
    } else {
      "This is not a text file, so there are no lines to compare."
    }
    return(paste0(
      head,
      "<p>",
      note,
      " In the console, <code>git.resolve()</code> asks which version stays.</p>"
    ))
  }
  parts <- conflict_parts(read_lines_raw(full)$text, swap)
  n <- sum(vapply(parts, \(p) !is.null(p$mine), logical(1)))
  if (n == 0) {
    return(paste0(head, "<p>No conflict markers are left in this file.</p>"))
  }
  k <- 0L
  tables <- character()
  for (j in seq_along(parts)) {
    p <- parts[[j]]
    if (is.null(p$mine)) {
      next
    }
    k <- k + 1L
    before <- if (j > 1) utils::tail(parts[[j - 1L]]$text, 3) else character()
    after <- if (j < length(parts)) {
      utils::head(parts[[j + 1L]]$text, 3)
    } else {
      character()
    }
    tables <- c(tables, view_clash(p, k, n, before, after, labels))
  }
  paste(c(head, tables), collapse = "\n")
}

view_clash <- function(p, k, n, before, after, labels) {
  mine <- html_escape(side_label(p$mine_label, labels$mine))
  theirs <- html_escape(side_label(p$theirs_label, labels$theirs))
  rows <- max(length(p$mine), length(p$theirs))
  cell <- function(lines, r, class) {
    text <- if (r <= length(lines)) view_lines(lines[r]) else ""
    paste0("<td class='", class, "'><pre>", text, "</pre></td>")
  }
  row <- function(r) {
    paste0(
      "<tr>",
      cell(p$mine, r, "mine"),
      cell(p$theirs, r, "theirs"),
      "</tr>"
    )
  }
  body <- if (rows == 0) {
    "<tr><td class='mine'></td><td class='theirs'></td></tr>"
  } else {
    vapply(seq_len(rows), row, character(1))
  }
  context <- function(lines) {
    paste0(
      "<tr><td colspan='2' class='ctx'><pre>",
      view_lines(lines),
      "</pre></td></tr>",
      collapse = ""
    )
  }
  note <- c(
    if (!length(p$mine)) "Mine removed these lines.",
    if (!length(p$theirs)) "Theirs removed these lines."
  )
  paste0(
    "<table><caption>Clash ",
    k,
    " of ",
    n,
    " (lines ",
    p$first,
    " to ",
    p$last,
    ")",
    if (length(note)) paste0(". ", paste(note, collapse = " ")),
    "</caption><thead><tr><th scope='col' class='mine'>Mine (",
    mine,
    ")</th><th scope='col' class='theirs'>Theirs (",
    theirs,
    ")</th></tr></thead><tbody>",
    if (length(before)) context(before),
    paste(body, collapse = ""),
    if (length(after)) context(after),
    "</tbody></table>"
  )
}

view_page <- function(repo_name, sections) {
  paste0(
    "<!DOCTYPE html><html lang='en'><head><meta charset='utf-8'>",
    "<title>Conflicts in ",
    html_escape(repo_name),
    "</title><style>",
    "body{font-family:system-ui,sans-serif;margin:1rem;color:#1a1a1a;background:#fff}",
    "table{border-collapse:collapse;table-layout:fixed;width:100%;margin:0 0 1.5rem}",
    "caption{text-align:left;font-weight:600;padding:.25rem 0}",
    "th,td{border:1px solid #767676;padding:.15rem .5rem;vertical-align:top;width:50%}",
    "th.mine,td.mine{background:#e3f0fb}th.theirs,td.theirs{background:#fdf0dc}",
    "td.ctx{background:#f2f2f2;color:#444}",
    "pre{margin:0;font-family:Consolas,monospace;font-size:.9rem;white-space:pre-wrap;overflow-wrap:anywhere}",
    "</style></head><body><h1>Conflicts in ",
    html_escape(repo_name),
    "</h1><p>Read-only. Answer in the R console with <code>git.resolve()</code>; ",
    "clash numbers here match the ones it asks about.</p>",
    paste(sections, collapse = "\n"),
    "</body></html>"
  )
}
