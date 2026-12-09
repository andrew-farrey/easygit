# The optional `template.yml` a template carries. It says what to leave out,
# what to rename and which text to change when a project is started from the
# template. It is data only: nothing in it is ever run, and it can only touch
# files inside the new project, never `.git`.

manifest_keys <- c("description", "skip", "rename", "replace")

# Read and check `template.yml` in the folder `root`. NULL when there is none.
read_template_manifest <- function(root, call = rlang::caller_env()) {
  file <- file.path(root, "template.yml")
  if (!file.exists(file)) {
    return(NULL)
  }
  # eval.expr = FALSE: a "!expr" tag in a template must never run R code.
  raw <- tryCatch(
    yaml::read_yaml(file, eval.expr = FALSE),
    error = \(e) {
      cli::cli_abort(
        c("Could not read {.file template.yml}.", "x" = conditionMessage(e)),
        call = call
      )
    }
  ) %||%
    list()
  if (!is.list(raw) || (length(raw) > 0 && is.null(names(raw)))) {
    cli::cli_abort(
      "{.file template.yml} must be a list of settings such as {.field skip} and {.field rename}.",
      call = call
    )
  }
  unknown <- setdiff(names(raw), manifest_keys)
  if (length(unknown)) {
    cli::cli_warn(
      "{.file template.yml} has {length(unknown)} unknown key{?s} ({.val {unknown}}) that {?is/are} ignored.",
      call = call
    )
  }

  skip <- as.character(unlist(raw$skip))
  rename <- unlist(raw$rename) %||% stats::setNames(character(), character())
  replace <- raw$replace %||% list()
  one_string <- \(x) is.character(x) && length(x) == 1 && !is.na(x)
  well_formed <- is.character(rename) &&
    (length(rename) == 0 || !is.null(names(rename))) &&
    is.list(replace) &&
    (length(replace) == 0 || !is.null(names(replace))) &&
    all(vapply(
      replace,
      \(edits) {
        is.list(edits) &&
          all(vapply(
            edits,
            \(e) is.list(e) && one_string(e$find) && one_string(e$with),
            logical(1)
          ))
      },
      logical(1)
    ))
  if (!well_formed) {
    cli::cli_abort(
      c(
        "{.file template.yml} has a {.field rename} or {.field replace} entry in the wrong shape.",
        "i" = "{.field rename} maps old paths to new ones. {.field replace} maps a file to a list of {.field find} and {.field with} pairs."
      ),
      call = call
    )
  }
  list(skip = skip, rename = rename, replace = replace)
}

# A simple glob as a regular expression, matched against paths relative to the
# project root, always with "/" separators. `*` stays inside one folder level,
# `?` is one character, and `**/` stands for any number of folders (or none). A
# pattern also matches everything inside a folder it names, so `data/`, `data`
# and `data/**` all mean the whole folder.
manifest_glob <- function(pattern) {
  pattern <- sub("/(\\*\\*)?$", "", pattern)
  x <- gsub("([][{}()+^$|\\\\.])", "\\\\\\1", pattern)
  x <- gsub("**/", "\001", x, fixed = TRUE)
  x <- gsub("*", "[^/]*", x, fixed = TRUE)
  x <- gsub("?", "[^/]", x, fixed = TRUE)
  x <- gsub("\001", "(.*/)?", x, fixed = TRUE)
  paste0("^", x, "(/.*)?$")
}

check_manifest_path <- function(path, what, call = rlang::caller_env()) {
  bad <- grepl("^(/|~|[A-Za-z]:)", path) |
    grepl("\\", path, fixed = TRUE) |
    grepl("(^|/)[.][.](/|$)", path) |
    grepl("(^|/)([.]git|git~[0-9]+)(/|$)", path, ignore.case = TRUE)
  if (any(bad)) {
    cli::cli_abort(
      c(
        "Every path in {.file template.yml} must stay inside the project, and never touch {.file .git}.",
        "x" = "In {.field {what}}: {.val {path[bad]}}"
      ),
      call = call
    )
  }
  invisible(path)
}

expand_name <- function(x, name) {
  gsub("{{name}}", name, x, fixed = TRUE)
}

# When a path is not found but differs from a real one only in capitals, say so.
case_hint <- function(files, wanted) {
  near <- files[tolower(files) == tolower(wanted)]
  if (length(near)) paste0(" Did you mean {.path ", near[[1]], "}?") else ""
}

# Every path in the manifest, checked before anything is written.
check_manifest <- function(manifest, name, call = rlang::caller_env()) {
  check_manifest_path(manifest$skip, "skip", call = call)
  check_manifest_path(names(manifest$rename), "rename", call = call)
  check_manifest_path(expand_name(manifest$rename, name), "rename", call = call)
  check_manifest_path(
    expand_name(names(manifest$replace), name),
    "replace",
    call = call
  )
  invisible(manifest)
}

# Where each path points, or "" for an ordinary file. Windows has no
# `Sys.readlink()`, so a link there shows up as a path that resolves somewhere
# other than where it sits (`normalizePath()` follows symbolic links and
# junctions). Only the last part is compared, so a link higher up is reported
# once, as itself.
link_targets <- function(paths) {
  if (.Platform$OS.type != "windows") {
    return(Sys.readlink(paths))
  }
  resolved <- normalizePath(paths, winslash = "/", mustWork = FALSE)
  here <- file.path(
    normalizePath(dirname(paths), winslash = "/", mustWork = FALSE),
    basename(paths)
  )
  moved <- tolower(resolved) != tolower(here)
  resolved[!moved] <- ""
  resolved
}

# Symbolic links inside a project (never `.git`). A link in a template could
# point at a file outside it, such as a person's `~/.Renviron`, and copying
# would pull that file in.
find_symlinks <- function(root, readlink = link_targets) {
  files <- list.files(
    root,
    recursive = TRUE,
    all.files = TRUE,
    no.. = TRUE,
    include.dirs = TRUE
  )
  files <- files[!grepl("^[.]git(/|$)", files)]
  links <- readlink(file.path(root, files))
  files[!is.na(links) & nzchar(links)]
}

refuse_symlinks <- function(
  root,
  readlink = link_targets,
  call = rlang::caller_env()
) {
  links <- find_symlinks(root, readlink)
  if (length(links)) {
    cli::cli_abort(
      c(
        "The template contains symbolic links, which easygit will not follow: {.path {links}}",
        "i" = "Ask the template's maintainers to replace them with real files."
      ),
      call = call
    )
  }
  invisible(root)
}

# Apply a manifest, in place, to a project folder that has just been copied
# from the template: skip, then rename, then replace. `replace` paths are the
# names after renaming.
apply_template_manifest <- function(
  root,
  manifest,
  name,
  call = rlang::caller_env()
) {
  check_manifest(manifest, name, call = call)
  refuse_symlinks(root, call = call)

  files <- list.files(root, recursive = TRUE, all.files = TRUE, no.. = TRUE)
  files <- files[!grepl("^[.]git(/|$)", files)]
  doomed <- character()
  for (pattern in manifest$skip) {
    hit <- files[grepl(manifest_glob(pattern), files)]
    if (length(hit) == 0) {
      near <- files[grepl(manifest_glob(pattern), files, ignore.case = TRUE)]
      hint <- if (length(near)) {
        paste0(
          " Did you mean {.path ",
          near[[1]],
          "}? Paths are case sensitive."
        )
      } else {
        ""
      }
      if (nzchar(hint) || !grepl("[*?]", pattern)) {
        cli::cli_warn(
          paste0(
            "{.file template.yml} skips {.path {pattern}}, which is not in the template.",
            hint
          ),
          call = call
        )
      }
    }
    doomed <- union(doomed, hit)
  }
  unlink(file.path(root, doomed))
  prune_empty_dirs(root)

  renamed <- character()
  for (from in names(manifest$rename)) {
    to <- expand_name(manifest$rename[[from]], name)
    if (!file.exists(file.path(root, from))) {
      current <- list.files(
        root,
        recursive = TRUE,
        all.files = TRUE,
        no.. = TRUE
      )
      cli::cli_warn(
        paste0(
          "{.file template.yml} renames {.path {from}}, which is not in the template.",
          case_hint(current, from)
        ),
        call = call
      )
      next
    }
    if (file.exists(file.path(root, to))) {
      cli::cli_abort(
        "Renaming {.path {from}} to {.path {to}} would overwrite a file that is already there.",
        call = call
      )
    }
    dir.create(
      dirname(file.path(root, to)),
      showWarnings = FALSE,
      recursive = TRUE
    )
    moved <- suppressWarnings(file.rename(
      file.path(root, from),
      file.path(root, to)
    ))
    if (!moved) {
      cli::cli_abort(
        "Could not rename {.path {from}} to {.path {to}}.",
        call = call
      )
    }
    renamed <- c(renamed, to)
  }
  prune_empty_dirs(root)

  replaced <- character()
  for (i in seq_along(manifest$replace)) {
    file <- expand_name(names(manifest$replace)[i], name)
    path <- file.path(root, file)
    if (!file.exists(path)) {
      cli::cli_warn(
        "{.file template.yml} changes text in {.path {file}}, which is not in the project.",
        call = call
      )
      next
    }
    bytes <- readBin(path, "raw", file.size(path))
    if (any(bytes == as.raw(0))) {
      cli::cli_warn(
        "{.path {file}} is a binary file, so the text in {.file template.yml} was not changed in it.",
        call = call
      )
      next
    }
    text <- rawToChar(bytes)
    for (edit in manifest$replace[[i]]) {
      if (!grepl(edit$find, text, fixed = TRUE, useBytes = TRUE)) {
        cli::cli_warn(
          "The text {.val {edit$find}} was not found in {.path {file}}, so it was not changed. The template may have changed since {.file template.yml} was written.",
          call = call
        )
        next
      }
      text <- gsub(
        edit$find,
        expand_name(edit$with, name),
        text,
        fixed = TRUE,
        useBytes = TRUE
      )
      replaced <- union(replaced, file)
    }
    writeBin(charToRaw(text), path)
  }
  invisible(list(skipped = doomed, renamed = renamed, replaced = replaced))
}

# Git does not track empty folders, so folders emptied by `skip` or `rename`
# are removed rather than left behind. `.git` is never touched.
prune_empty_dirs <- function(root) {
  dirs <- list.dirs(root, recursive = TRUE, full.names = FALSE)
  dirs <- dirs[nzchar(dirs) & !grepl("^[.]git(/|$)", dirs)]
  for (d in dirs[order(nchar(dirs), decreasing = TRUE)]) {
    full <- file.path(root, d)
    if (length(list.files(full, all.files = TRUE, no.. = TRUE)) == 0) {
      unlink(full, recursive = TRUE)
    }
  }
  invisible()
}
