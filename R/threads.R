# A "thread" is the conversation on an issue or a merge / pull request: the
# opening description followed by what people said, oldest first. Both
# git.issue_show() and git.mr_show() return one and share this printer.

thread_entry <- function(
  kind,
  author,
  created,
  body,
  file = NA_character_
) {
  list(
    kind = kind,
    author = as.character(author),
    created = as_time(as.character(created)),
    body = if (is.na(body[1])) "" else as.character(body),
    file = as.character(file)
  )
}

# Description first, then everything else in time order (unknown times last).
thread_table <- function(head, entries) {
  rows <- c(list(head), entries)
  out <- tibble::tibble(
    kind = vapply(rows, \(r) r$kind, character(1)),
    author = vapply(rows, \(r) r$author, character(1)),
    created = as.POSIXct(
      vapply(rows, \(r) as.numeric(r$created), numeric(1)),
      origin = "1970-01-01",
      tz = "UTC"
    ),
    body = vapply(rows, \(r) r$body, character(1)),
    file = vapply(rows, \(r) r$file, character(1))
  )
  keep_first <- out$kind == "description"
  ord <- c(
    which(keep_first),
    which(!keep_first)[order(out$created[!keep_first], na.last = TRUE)]
  )
  out[ord, , drop = FALSE]
}

thread_labels <- function(rec, gitlab) {
  if (gitlab) {
    as.character(unlist(rec$labels))
  } else {
    vapply(
      rec$labels %||% list(),
      \(l) as.character(pick(l, "name")),
      character(1)
    )
  }
}

thread_info <- function(x) {
  attr(x, "issue") %||% attr(x, "request")
}

#' @export
print.easygit_thread <- function(x, ...) {
  info <- thread_info(x)
  state_col <- if (info$state == "opened") {
    cli::col_green
  } else if (info$state == "merged") {
    cli::col_magenta
  } else {
    cli::col_silver
  }
  cli::cat_line(
    cli::style_bold(paste0(
      info$sigil,
      format(info$id, scientific = FALSE)
    )),
    " ",
    state_col(info$state),
    if (isTRUE(info$draft)) cli::col_yellow(" [draft]"),
    "  ",
    cli::style_bold(info$title),
    if (length(info$labels)) {
      cli::col_silver(paste0("  [", paste(info$labels, collapse = ", "), "]"))
    }
  )
  cli::cat_line(
    if (!is.null(info$branches)) cli::col_silver(paste0(info$branches, "  ")),
    cli::col_silver(info$url)
  )
  ago <- fmt_ago(x$created)
  for (i in seq_len(nrow(x))) {
    where <- if ("file" %in% names(x) && !is.na(x$file[i])) {
      paste0(" on ", x$file[i])
    } else {
      ""
    }
    verb <- switch(
      x$kind[i],
      description = "opened this",
      system = "noted",
      review = "reviewed",
      inline = paste0("commented", where),
      "commented"
    )
    cli::cat_line()
    cli::cat_line(
      cli::style_bold(x$author[i]),
      " ",
      cli::col_silver(paste(verb, ago[i]))
    )
    if (nzchar(x$body[i])) {
      cli::cat_line(paste0("  ", strsplit(x$body[i], "\r?\n")[[1]]))
    } else if (x$kind[i] == "description") {
      cli::cat_line(cli::col_silver("  (no description)"))
    }
  }
  n <- sum(x$kind %in% c("comment", "inline", "review"))
  cli::cat_line()
  cli::cat_line(cli::col_silver(paste0(
    n,
    " comment",
    if (n != 1) "s",
    ". Add one with ",
    info$hint,
    "."
  )))
  invisible(x)
}
