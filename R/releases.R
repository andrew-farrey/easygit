#' Releases on GitHub and GitLab
#'
#' A *release* is a tag with a page on the server: a title, notes describing
#' what changed, and (on the website) downloadable files. People watching the
#' project are notified when you publish one. These commands use one vocabulary
#' for GitHub and GitLab. The tag itself is made by [git.tag_new()].
#'
#' * `git.release()` lists them, newest first.
#' * `git.release_show()` reads one: its notes and the files attached to it.
#' * `git.release_new()` publishes one for a tag.
#' * `git.release_delete()` removes one. The tag stays unless you ask for it to
#'   go too.
#'
#' Publishing and deleting notify or affect other people, so each asks for
#' confirmation (deleting the tag as well asks twice). In scripts they refuse
#' unless you pass `confirm = FALSE`. Listing and reading change nothing.
#'
#' The tag must be on the server. Either push it first
#' (`git.tag_new("v1.0.0", push = TRUE)`), or give `target`, the branch the
#' server should tag, and it creates the tag for you.
#'
#' GitHub can hold a release back as a `draft` (visible only to people who can
#' write to the project) or mark it a `prerelease`. GitLab has neither, and
#' says so rather than quietly publishing.
#'
#' @param tag The tag's name, for example `"v1.0.0"`.
#' @param title The release's title. Defaults to the tag name.
#' @param notes What changed. Markdown is fine.
#' @param draft,prerelease GitHub only: hold the release back as a draft, or
#'   mark it as not yet stable.
#' @param target The branch (or commit) to tag, when `tag` is not on the server
#'   yet. Leave `NULL` when you already pushed the tag.
#' @param delete_tag Also delete the tag on the server. Anyone who relies on it
#'   loses it.
#' @param n How many releases to list.
#' @param confirm Set to `FALSE` to skip the confirmation question (scripts).
#' @param repo Path to the repository.
#' @param remote Remote name, or a project address such as
#'   `"https://git.mycompany.com/team/project"`.
#'
#' @return `git.release()` returns a tibble with `tag`, `title`, `draft`,
#'   `prerelease`, `author`, `created`, `url`, `notes`, and the provider's full
#'   record in `raw`. `git.release_show()` returns the release's files as a
#'   tibble (`name`, `size`, `url`), with the release itself in its `release`
#'   attribute. The others invisibly return the affected release as a one-row
#'   tibble.
#' @family saving work
#' @export
#' @examples
#' \dontrun{
#' git.tag_new("v1.0.0", "First stable version", push = TRUE)
#' git.release_new("v1.0.0", notes = "First stable version.")
#' git.release()
#' git.release_show("v1.0.0")
#'
#' # Let the server make the tag on main in one step
#' git.release_new("v1.1.0", target = "main", notes = "Adds the trend figure.")
#' }
git.release <- function(n = 20, repo = ".", remote = NULL) {
  ctx <- provider_context(repo, remote)
  items <- release_items(ctx, n)
  release_table(ctx, items)
}

release_items <- function(ctx, n, call = rlang::caller_env()) {
  api_list(
    ctx,
    paste0(
      if (ctx$provider == "gitlab") "/projects/" else "/repos/",
      ctx$project_id,
      "/releases"
    ),
    n = n,
    call = call
  )
}

release_table <- function(ctx, items) {
  gitlab <- ctx$provider == "gitlab"
  out <- tibble::tibble(
    tag = pick_chr(items, "tag_name"),
    title = pick_chr(items, "name"),
    draft = if (gitlab) {
      rep(FALSE, length(items))
    } else {
      pick_lgl(items, "draft")
    },
    prerelease = if (gitlab) {
      pick_lgl(items, "upcoming_release")
    } else {
      pick_lgl(items, "prerelease")
    },
    author = if (gitlab) {
      pick_chr(items, "author", "username")
    } else {
      pick_chr(items, "author", "login")
    },
    created = as_time(pick_chr(
      items,
      if (gitlab) "released_at" else "published_at"
    )),
    url = if (gitlab) {
      pick_chr(items, "_links", "self")
    } else {
      pick_chr(items, "html_url")
    },
    notes = pick_chr(items, if (gitlab) "description" else "body")
  )
  out$draft[is.na(out$draft)] <- FALSE
  out$prerelease[is.na(out$prerelease)] <- FALSE
  out$title[is.na(out$title) | !nzchar(out$title)] <- out$tag[
    is.na(out$title) | !nzchar(out$title)
  ]
  out$notes[is.na(out$notes)] <- ""
  out$provider <- rep(ctx$provider, nrow(out))
  out$raw <- items
  structure(out, class = c("easygit_release", class(out)))
}

#' @export
print.easygit_release <- function(x, ...) {
  if (nrow(x) == 0) {
    cli::cat_line(
      "No releases yet. Publish one with git.release_new(\"v1.0.0\")."
    )
    return(invisible(x))
  }
  ago <- fmt_ago(x$created)
  width <- max(nchar(x$tag), 8L)
  for (i in seq_len(nrow(x))) {
    flags <- c(
      if (x$draft[i]) "draft",
      if (x$prerelease[i]) "prerelease"
    )
    cli::cat_line(
      cli::style_bold(format(x$tag[i], width = width)),
      " ",
      if (x$title[i] != x$tag[i]) paste0(x$title[i], "  "),
      cli::col_silver(paste0(
        "(",
        paste(
          c(x$author[i], ago[i], flags)[!is.na(c(x$author[i], ago[i], flags))],
          collapse = ", "
        ),
        ")"
      ))
    )
  }
  invisible(x)
}

# A release is looked up in the list, not by tag, so a GitHub draft (which the
# by-tag endpoint hides) can still be found.
release_find <- function(ctx, tag, call = rlang::caller_env()) {
  if (missing(tag) || !is.character(tag) || length(tag) != 1 || !nzchar(tag)) {
    cli::cli_abort(
      c(
        "Give the release's tag, e.g. {.code git.release_show(\"v1.0.0\")}.",
        "i" = "List them with {.code git.release()}."
      ),
      call = call
    )
  }
  items <- release_items(ctx, 100L, call = call)
  hit <- which(pick_chr(items, "tag_name") == tag)
  if (length(hit) == 0) {
    cli::cli_abort(
      c(
        "No release has the tag {.val {tag}}.",
        "i" = "List them with {.code git.release()}."
      ),
      call = call
    )
  }
  items[[hit[1]]]
}

#' @rdname git.release
#' @export
git.release_show <- function(tag, repo = ".", remote = NULL) {
  ctx <- provider_context(repo, remote)
  rec <- release_find(ctx, tag)
  gitlab <- ctx$provider == "gitlab"
  files <- if (gitlab) {
    c(
      pick(rec, "assets", "links", .default = list()),
      pick(rec, "assets", "sources", .default = list())
    )
  } else {
    pick(rec, "assets", .default = list())
  }
  out <- tibble::tibble(
    name = pick_chr(files, if (gitlab) "name" else "name"),
    size = if (gitlab) {
      rep(NA_real_, length(files))
    } else {
      pick_num(files, "size")
    },
    url = if (gitlab) {
      vapply(
        files,
        \(f) as.character(pick(f, "url", .default = NA_character_)),
        character(1)
      )
    } else {
      pick_chr(files, "browser_download_url")
    }
  )
  if (gitlab && nrow(out)) {
    out$name <- ifelse(
      is.na(out$name),
      basename(sub("[?].*$", "", out$url)),
      out$name
    )
  }
  row <- release_table(ctx, list(rec))
  structure(
    out,
    class = c("easygit_release_files", class(out)),
    release = row
  )
}

#' @export
print.easygit_release_files <- function(x, ...) {
  row <- attr(x, "release")
  state <- c(
    if (row$draft) "draft",
    if (row$prerelease) "prerelease"
  )
  cli::cat_line(
    cli::style_bold(row$tag),
    if (row$title != row$tag) paste0("  ", row$title),
    if (length(state)) cli::col_yellow(paste0("  [", state, "]"))
  )
  cli::cat_line(cli::col_silver(paste0(
    row$author,
    if (!is.na(row$created)) paste0(", ", fmt_ago(row$created)),
    "  ",
    row$url
  )))
  cli::cat_line()
  if (nzchar(row$notes)) {
    cli::cat_line(paste0("  ", strsplit(row$notes, "\r?\n")[[1]]))
  } else {
    cli::cat_line(cli::col_silver("  (no notes)"))
  }
  cli::cat_line()
  if (nrow(x) == 0) {
    cli::cat_line(cli::col_silver("No files attached."))
  } else {
    cli::cat_line(cli::col_silver("Files:"))
    for (i in seq_len(nrow(x))) {
      cli::cat_line(
        "  ",
        x$name[i],
        if (!is.na(x$size[i])) {
          cli::col_silver(paste0("  ", format_size(x$size[i])))
        }
      )
    }
  }
  invisible(x)
}

format_size <- function(bytes) {
  format(structure(bytes, class = "object_size"), units = "auto")
}

#' @rdname git.release
#' @export
git.release_new <- function(
  tag,
  title = NULL,
  notes = "",
  draft = FALSE,
  prerelease = FALSE,
  target = NULL,
  confirm = TRUE,
  repo = ".",
  remote = NULL
) {
  if (
    missing(tag) ||
      !is.character(tag) ||
      length(tag) != 1 ||
      !nzchar(tag) ||
      grepl("[[:space:]]", tag)
  ) {
    cli::cli_abort(c(
      "A release needs the name of a tag, without spaces.",
      "i" = "Try {.code git.release_new(\"v1.0.0\")}. Make the tag first with {.code git.tag_new(\"v1.0.0\", push = TRUE)}."
    ))
  }
  ctx <- provider_context(repo, remote)
  gitlab <- ctx$provider == "gitlab"
  if (gitlab && (isTRUE(draft) || isTRUE(prerelease))) {
    cli::cli_abort(c(
      "GitLab releases cannot be drafts or pre-releases.",
      "i" = "Leave out {.arg draft} and {.arg prerelease}, or publish it later when it is ready."
    ))
  }
  if (is.null(target) && !tag_on_server(ctx, tag)) {
    cli::cli_abort(c(
      "The tag {.val {tag}} is not on {.field {ctx$host}} yet.",
      "i" = "Push it first: {.code git.tag_new(\"{tag}\", push = TRUE)}.",
      "i" = "Or let the server make it: {.code git.release_new(\"{tag}\", target = \"main\")}."
    ))
  }
  title <- title %||% tag
  confirm_action(
    what = paste0(
      "publish release ",
      tag,
      " of ",
      ctx$path,
      if (isTRUE(draft)) " as a draft" else " (people watching it are notified)"
    ),
    details = c(
      paste0("title: ", title),
      if (nzchar(notes)) paste0("notes: ", first_line(notes)),
      if (!is.null(target)) paste0("tag created from: ", target)
    ),
    confirm = confirm
  )
  rec <- if (gitlab) {
    body <- list(tag_name = tag, name = title, description = notes)
    body$ref <- target
    api_call(
      ctx,
      paste0("/projects/", ctx$project_id, "/releases"),
      method = "POST",
      body = body
    )
  } else {
    body <- list(
      tag_name = tag,
      name = title,
      body = notes,
      draft = isTRUE(draft),
      prerelease = isTRUE(prerelease)
    )
    body$target_commitish <- target
    api_call(
      ctx,
      paste0("/repos/", ctx$project_id, "/releases"),
      method = "POST",
      body = body
    )
  }
  url <- if (gitlab) {
    pick(rec, "_links", "self", .default = NA_character_)
  } else {
    pick(rec, "html_url", .default = NA_character_)
  }
  cli::cli_alert_success("Published release {.field {tag}}: {.url {url}}")
  invisible(release_table(ctx, list(rec)))
}

tag_on_server <- function(ctx, tag) {
  path <- if (ctx$provider == "gitlab") {
    paste0(
      "/projects/",
      ctx$project_id,
      "/repository/tags/",
      utils::URLencode(tag, reserved = TRUE)
    )
  } else {
    paste0("/repos/", ctx$project_id, "/git/ref/tags/", tag)
  }
  tryCatch(
    {
      api_call(ctx, path)
      TRUE
    },
    error = function(e) FALSE
  )
}

#' @rdname git.release
#' @export
git.release_delete <- function(
  tag,
  delete_tag = FALSE,
  confirm = TRUE,
  repo = ".",
  remote = NULL
) {
  ctx <- provider_context(repo, remote)
  rec <- release_find(ctx, tag)
  gitlab <- ctx$provider == "gitlab"
  confirm_action(
    what = paste0(
      "delete release ",
      tag,
      " of ",
      ctx$path,
      if (isTRUE(delete_tag)) {
        " AND its tag on the server (anyone relying on the tag loses it)"
      } else {
        " (the tag stays)"
      }
    ),
    level = if (isTRUE(delete_tag)) 2L else 1L,
    confirm = confirm
  )
  if (gitlab) {
    api_call(
      ctx,
      paste0(
        "/projects/",
        ctx$project_id,
        "/releases/",
        utils::URLencode(tag, reserved = TRUE)
      ),
      method = "DELETE"
    )
  } else {
    api_call(
      ctx,
      paste0("/repos/", ctx$project_id, "/releases/", rec$id),
      method = "DELETE"
    )
  }
  cli::cli_alert_success("Deleted release {.field {tag}}.")
  if (isTRUE(delete_tag)) {
    api_call(
      ctx,
      if (gitlab) {
        paste0(
          "/projects/",
          ctx$project_id,
          "/repository/tags/",
          utils::URLencode(tag, reserved = TRUE)
        )
      } else {
        paste0("/repos/", ctx$project_id, "/git/refs/tags/", tag)
      },
      method = "DELETE"
    )
    cli::cli_alert_success(
      "Deleted tag {.field {tag}} on {.field {ctx$host}}. Your own copy still has it; remove that with {.code git.tag_delete(\"{tag}\")}."
    )
  }
  invisible(release_table(ctx, list(rec)))
}
