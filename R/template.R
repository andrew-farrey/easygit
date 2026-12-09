#' List and start from institutional templates
#'
#' Many institutions keep project templates on their GitLab or GitHub: a folder
#' of conventions, starter scripts and docs that every new project begins from.
#' `git.template()` lists the templates your institution offers.
#'
#' Tell easygit where the templates live once, for example in your `.Rprofile`:
#'
#' ```r
#' options(easygit.template_source = "git.mycompany.com/standards/project-templates")
#' ```
#'
#' The first part is the server and the rest is the GitLab group (or GitHub
#' organization or user) that holds one project per template. If you leave the
#' server out, give it in `host`.
#'
#' A template that holds only a README is a placeholder, shown as `"stub"`.
#'
#' `git.template_new()` starts a new project from one template. It downloads
#' the template, leaves its history behind, applies the template's own
#' adaptation rules (see below), starts a fresh repository and makes one first
#' commit on your computer. Nothing is pushed unless you ask.
#'
#' @section The template.yml file:
#' A template can carry a `template.yml` that tells easygit how to adapt it.
#' It is read as data and never run. Without one, the template is copied as it
#' is.
#'
#' ```yaml
#' skip:                 # files to leave out (globs: *, ?, **/)
#'   - README.md
#'   - "**/.gitkeep"
#' rename:               # {{name}} is the new project's name
#'   README.project.md: README.md
#'   project.Rproj: "{{name}}.Rproj"
#' replace:              # literal text, in the file's name after renaming
#'   config/project.R:
#'     - find: 'name = "example-project"'
#'       with: 'name = "{{name}}"'
#' ```
#'
#' Steps run in the order skip, rename, replace. A pattern such as `data/` also
#' skips everything inside that folder. Every path must stay inside the project
#' and may never touch `.git`; all of them are checked before anything is
#' written. A template that holds symbolic links is refused. A `replace` whose
#' text is not found gives a warning, which usually means the template changed
#' and its `template.yml` did not.
#'
#' @param source Where the templates live: a GitLab group or subgroup path, or a
#'   GitHub organization or user. May start with the server name, as in the
#'   example above. `NULL` uses `getOption("easygit.template_source")`.
#' @param host Server name, for example `"git.mycompany.com"`. Overrides a
#'   server named in `source`.
#' @param template The template to start from: its name in `source`, a full
#'   `"group/name"` path on `host`, or a clone address.
#' @param name Name of the new project. Letters, digits, `.`, `_` and `-`.
#'   It replaces `{{name}}` in the template's `template.yml`.
#' @param path Folder for the new project. Defaults to `name` in the current
#'   folder. It must not exist or must be empty.
#' @param create Also create the project on the server and connect it (see
#'   [git.project_new()]). Default `FALSE`: the new project stays on your
#'   computer.
#' @param group GitLab group or GitHub organization for the new project when
#'   `create = TRUE`. `NULL` means your own account.
#' @param visibility `"private"` (the default), `"internal"` or `"public"`, for
#'   `create = TRUE`.
#' @param push Also push the first commit. Needs `create = TRUE`.
#' @param method `"auto"` (the default) uses GitHub's own "generate from
#'   template" when the template is on GitHub, is marked as a template
#'   repository and `create = TRUE`, and otherwise downloads and re-initializes
#'   it. `"clone"` always downloads. `"native"` insists on GitHub's route and
#'   says what is missing when it cannot.
#' @param confirm Set to `FALSE` to skip the confirmation question (scripts).
#'
#' @return `git.template()` returns a tibble with one row per template:
#'   `name`, `description`, `status` (`"ready"` or `"stub"`), `manifest` (does it
#'   carry a `template.yml`), `is_template` (GitHub's template flag, `NA` on
#'   GitLab), `provider`, `host`, `project`, `url`, `clone_url` and the
#'   provider's full record in `raw`. `git.template_new()` invisibly returns a
#'   one-row tibble: `path`, `template`, `template_commit` (the template's
#'   commit it was made from), `name`, `method`, and `project`, the server
#'   project's row when `create = TRUE`.
#' @family setup
#' @export
#' @examples
#' \dontrun{
#' options(easygit.template_source = "git.mycompany.com/standards/project-templates")
#' git.template()
#' git.template_new("base", "analysis-2026")
#'
#' # Also create the project on the server and push the first commit:
#' git.template_new("base", "analysis-2026", create = TRUE, push = TRUE)
#' }
git.template <- function(source = NULL, host = NULL) {
  src <- parse_template_source(source, host)
  ctx <- server_context(src$host)
  gitlab <- ctx$provider == "gitlab"

  items <- if (gitlab) {
    api_list(
      ctx,
      paste0(
        "/groups/",
        utils::URLencode(src$path, reserved = TRUE),
        "/projects"
      ),
      query = list(
        include_subgroups = "false",
        with_shared = "false",
        archived = "false",
        order_by = "name",
        sort = "asc"
      ),
      n = .Machine$integer.max
    )
  } else {
    tryCatch(
      api_list(
        ctx,
        paste0("/orgs/", src$path, "/repos"),
        n = .Machine$integer.max
      ),
      error = \(e) {
        if (!grepl("HTTP 404", conditionMessage(e), fixed = TRUE)) {
          stop(e)
        }
        # A person's own list includes private repositories only when it is
        # asked for as "mine"; the public list of a user never does.
        me <- tryCatch(pick(api_call(ctx, "/user"), "login"), error = \(e) NA)
        if (!is.na(me) && tolower(me) == tolower(src$path)) {
          api_list(
            ctx,
            "/user/repos",
            query = list(affiliation = "owner"),
            n = .Machine$integer.max
          )
        } else {
          api_list(
            ctx,
            paste0("/users/", src$path, "/repos"),
            n = .Machine$integer.max
          )
        }
      }
    )
  }

  tops <- lapply(
    cli::cli_progress_along(items, "Looking at the templates"),
    \(i) template_top_level(ctx, items[[i]])
  )
  out <- tibble::tibble(
    name = pick_chr(items, if (gitlab) "path" else "name"),
    description = pick_chr(items, "description"),
    status = vapply(
      tops,
      \(top) if (all(top %in% c("README.md", ".gitkeep"))) "stub" else "ready",
      character(1)
    ),
    manifest = vapply(tops, \(top) "template.yml" %in% top, logical(1)),
    is_template = if (gitlab) {
      rep(NA, length(items))
    } else {
      pick_lgl(items, "is_template")
    },
    provider = rep(ctx$provider, length(items)),
    host = rep(ctx$host, length(items)),
    project = pick_chr(
      items,
      if (gitlab) "path_with_namespace" else "full_name"
    ),
    url = pick_chr(items, if (gitlab) "web_url" else "html_url"),
    clone_url = pick_chr(
      items,
      if (gitlab) "http_url_to_repo" else "clone_url"
    ),
    raw = items
  )
  structure(out, class = c("easygit_templates", class(out)))
}

#' @export
print.easygit_templates <- function(x, ...) {
  if (nrow(x) == 0) {
    cli::cat_line("No templates found.")
    return(invisible(x))
  }
  width <- min(max(nchar(x$name)), 40L)
  for (i in seq_len(nrow(x))) {
    cli::cat_line(
      format(x$name[i], width = width),
      " ",
      format(x$status[i], width = 5),
      " ",
      if (x$manifest[i]) "template.yml" else cli::col_silver("plain copy "),
      if (!is.na(x$description[i]) && nzchar(x$description[i])) {
        cli::col_silver(paste0("  ", substr(x$description[i], 1, 50)))
      }
    )
  }
  invisible(x)
}

# Where the templates live. `source` may start with the server's name, so one
# option can carry both: "git.mycompany.com/standards/project-templates".
parse_template_source <- function(
  source = NULL,
  host = NULL,
  call = rlang::caller_env()
) {
  source <- source %||% getOption("easygit.template_source")
  if (!is.character(source) || length(source) != 1 || !nzchar(source)) {
    cli::cli_abort(
      c(
        "easygit does not know where your templates live.",
        "i" = "Set it once, for example in your {.file .Rprofile}: {.code options(easygit.template_source = \"git.mycompany.com/standards/project-templates\")}.",
        "i" = "Or give {.arg source} (and {.arg host}) in the call."
      ),
      call = call
    )
  }
  source <- gsub("^/+|/+$", "", sub("^https?://", "", source))
  parts <- strsplit(source, "/", fixed = TRUE)[[1]]
  if (
    is.null(host) && length(parts) > 1 && grepl(".", parts[1], fixed = TRUE)
  ) {
    host <- parts[1]
    source <- paste(parts[-1], collapse = "/")
  }
  list(host = host, path = source)
}

# The names at the top level of a template's repository. A missing or empty
# repository answers 404, which means there is nothing in it.
template_top_level <- function(ctx, rec) {
  entries <- tryCatch(
    if (ctx$provider == "gitlab") {
      api_list(
        ctx,
        paste0("/projects/", rec$id, "/repository/tree"),
        n = .Machine$integer.max
      )
    } else {
      # GitHub answers a folder's whole listing in one call.
      api_call(ctx, paste0("/repos/", rec$full_name, "/contents"))
    },
    error = \(e) {
      if (!grepl("HTTP 404", conditionMessage(e), fixed = TRUE)) {
        stop(e)
      }
      list()
    }
  )
  pick_chr(entries, "name")
}

#' @rdname git.template
#' @export
git.template_new <- function(
  template,
  name,
  path = name,
  source = NULL,
  host = NULL,
  create = FALSE,
  group = NULL,
  visibility = c("private", "internal", "public"),
  push = FALSE,
  method = c("auto", "clone", "native"),
  confirm = TRUE
) {
  if (missing(template)) {
    template <- NULL
  }
  if (!is.character(template) || length(template) != 1 || !nzchar(template)) {
    cli::cli_abort(c(
      "{.arg template} must say which template to start from.",
      "i" = "See the choices with {.code git.template()}, then try {.code git.template_new(\"base\", \"analysis-2026\")}."
    ))
  }
  if (missing(name)) {
    name <- NULL
  }
  check_template_name(name)
  visibility <- rlang::arg_match(visibility)
  method <- rlang::arg_match(method)
  if (isTRUE(push) && !isTRUE(create)) {
    cli::cli_abort(
      "{.code push = TRUE} needs {.code create = TRUE}: there is no project on the server to push to yet."
    )
  }

  if (method == "native" && !isTRUE(create)) {
    cli::cli_abort(
      "{.code method = \"native\"} needs {.code create = TRUE}: GitHub makes the new repository on the server."
    )
  }

  tpl <- resolve_template(template, source, host)
  warn_synced_folder(dirname(path))
  if (file.exists(path) && !dir.exists(path)) {
    cli::cli_abort(c(
      "{.path {path}} is a file, not a folder.",
      "i" = "Choose another folder with {.arg path}."
    ))
  }
  if (
    dir.exists(path) &&
      length(list.files(path, all.files = TRUE, no.. = TRUE)) > 0
  ) {
    cli::cli_abort(c(
      "The folder {.path {path}} already exists and is not empty.",
      "i" = "Choose another folder with {.arg path}."
    ))
  }
  # Ask before doing any work, so a "no" (or a script that cannot answer) leaves
  # the computer untouched.
  server <- if (isTRUE(create)) {
    clean_host(
      host %||%
        (if (!is.na(tpl$host)) tpl$host) %||%
        pick_auth_host(only_signed_in = TRUE)
    )
  }
  if (isTRUE(create)) {
    confirm_action(
      what = paste0(
        "create a ",
        visibility,
        " project called '",
        name,
        "' ",
        if (is.null(group)) "in your own account" else paste0("in ", group),
        " on ",
        server
      ),
      details = c(
        "Your new folder will be connected to it",
        if (visibility == "public") {
          "Anyone on the internet will be able to see it, so check the template's files first"
        },
        if (isTRUE(push)) "The first commit will be pushed to it"
      ),
      confirm = confirm
    )
  }

  # Download the template once, here, and check all of it (placeholder, links,
  # every path in template.yml) before anything is written or created anywhere.
  fetched <- fetch_template(tpl, name)

  # Which route? Only GitHub can generate a repository from a template, so ask
  # the template's server what it is, and whether the repository is flagged as a
  # template, but only when it is the server the new project goes to. For
  # "auto", a lookup that fails just means the download route is used.
  looked <- NULL
  if (
    isTRUE(create) &&
      method != "clone" &&
      !is.na(tpl$host) &&
      identical(tpl$host, server)
  ) {
    looked <- if (method == "auto") {
      tryCatch(template_lookup(tpl), error = \(e) NULL)
    } else {
      template_lookup(tpl)
    }
  }
  tpl_ctx <- looked$ctx
  method <- choose_template_method(
    method,
    provider = tpl_ctx$provider %||% NA_character_,
    host = server,
    template_host = tpl$host,
    is_template = looked$is_template %||% NA,
    create = create,
    visibility = visibility
  )

  outer <- tryCatch(
    gert::git_find(dirname(normalizePath(
      path,
      winslash = "/",
      mustWork = FALSE
    ))),
    error = \(e) NULL
  )
  if (!is.null(outer)) {
    cli::cli_alert_warning(
      "{.path {path}} is inside another Git repository ({.path {outer}}). The new project is its own repository, but the outer one will see the folder too."
    )
  }

  # From here on we write to the destination. If anything fails, take back only
  # what this call put there.
  first_new <- if (!dir.exists(path)) {
    top <- normalizePath(path, winslash = "/", mustWork = FALSE)
    while (!dir.exists(dirname(top))) {
      top <- dirname(top)
    }
    top
  }
  finished <- FALSE
  on.exit(
    if (!finished) {
      if (!is.null(first_new)) {
        gone <- file.exists(first_new)
        unlink(first_new, recursive = TRUE, force = TRUE)
        if (gone) {
          cli::cli_alert_info(
            "Removed the unfinished folder {.path {first_new}}."
          )
        }
      } else {
        unlink(
          list.files(path, all.files = TRUE, no.. = TRUE, full.names = TRUE),
          recursive = TRUE,
          force = TRUE
        )
        cli::cli_alert_info(
          "Emptied the unfinished folder {.path {path}}."
        )
      }
    },
    add = TRUE
  )
  project <- NULL
  adapted <- FALSE
  if (method == "native") {
    made <- template_start_native(
      tpl,
      tpl_ctx,
      name,
      path,
      group,
      visibility,
      push,
      fetched
    )
    if (!is.null(made$error)) {
      # Once the repository is downloaded the folder stays, so nothing done on
      # the server or on the computer is lost.
      finished <- made$kept
      stop(made$error)
    }
    project <- made$project
    adapted <- made$adapted
  } else {
    template_start_clone(fetched, tpl, name, path)
  }
  finished <- TRUE

  root <- normalizePath(path, winslash = "/")
  cli::cli_alert_success(
    "Started {.field {name}} from template {.field {tpl$label}} in {.path {root}}"
  )
  if (method == "clone" && isTRUE(create)) {
    project <- tryCatch(
      git.project_new(
        name = name,
        visibility = visibility,
        group = group,
        host = server,
        connect = TRUE,
        push = isTRUE(push),
        confirm = FALSE,
        repo = path
      ),
      error = \(e) {
        cli::cli_alert_warning(
          "Your new project is safe on your computer in {.path {root}}, but it was not created on the server."
        )
        cli::cli_alert_info(
          "Once the problem below is fixed, run {.code git.project_new(push = TRUE, repo = \"{root}\")}."
        )
        stop(e)
      }
    )
  }
  if (!isTRUE(push)) {
    if (!isTRUE(create)) {
      cli::cli_alert_info(
        "The first commit is on your computer only: nothing has been pushed. Put it on the server with {.code git.project_new(push = TRUE, repo = \"{root}\")}."
      )
    } else if (method == "clone") {
      cli::cli_alert_info(
        "The first commit is on your computer only: nothing has been pushed. Send it with {.code git.push(repo = \"{root}\")}."
      )
    } else if (adapted) {
      cli::cli_alert_info(
        "Nothing has been pushed: the commit that adapts the template is on your computer only. Send it with {.code git.push(repo = \"{root}\")}."
      )
    }
  }
  invisible(tibble::tibble(
    path = root,
    template = tpl$label,
    template_commit = fetched$commit_id,
    name = name,
    method = method,
    project = list(project)
  ))
}

# Download the template into a temporary folder that lasts as long as the
# caller, and check everything that could be wrong with it before any file is
# written: that it is not a placeholder, holds no symbolic links, and that every
# path in its template.yml is safe.
fetch_template <- function(tpl, name, call = rlang::caller_env()) {
  clone_dir <- file.path(withr::local_tempdir(.local_envir = call), "template")
  tryCatch(
    gert_clone(url = tpl$url, path = clone_dir, verbose = FALSE),
    error = \(e) {
      explain_error(
        e,
        paste0("download the template ", tpl$label),
        call = call
      )
    }
  )
  top <- setdiff(list.files(clone_dir, all.files = TRUE, no.. = TRUE), ".git")
  if (all(top %in% c("README.md", ".gitkeep"))) {
    cli::cli_abort(
      c(
        "The template {.val {tpl$label}} is a placeholder with no files in it yet.",
        "i" = "See which templates are ready with {.code git.template()}."
      ),
      call = call
    )
  }
  refuse_symlinks(clone_dir, call = call)
  manifest <- read_template_manifest(clone_dir, call = call)
  if (!is.null(manifest)) {
    check_manifest(manifest, name, call = call)
  }
  list(
    dir = clone_dir,
    top = top,
    commit_id = gert::git_commit_id(repo = clone_dir),
    branch = template_branch(clone_dir),
    manifest = manifest
  )
}

# The branch a template is on, so a project started from it follows the same
# habit (main or master). Anything unusual falls back to "main".
template_branch <- function(dir) {
  branch <- tryCatch(gert::git_branch(repo = dir), error = \(e) NULL)
  if (
    is.character(branch) &&
      length(branch) == 1 &&
      !is.na(branch) &&
      grepl("^[A-Za-z0-9._-]+$", branch)
  ) {
    branch
  } else {
    "main"
  }
}

# Ask the template's server what it is and, on GitHub, whether the repository
# is marked as a template repository.
template_lookup <- function(tpl) {
  ctx <- server_context(tpl$host)
  is_template <- NA
  if (ctx$provider == "github") {
    rec <- api_call(ctx, paste0("/repos/", template_project_path(tpl$url)))
    is_template <- isTRUE(pick(rec, "is_template"))
  }
  list(ctx = ctx, is_template = is_template)
}

# The clone route: copy the downloaded template into a new folder, adapt it,
# start a repository and make the first commit.
template_start_clone <- function(fetched, tpl, name, path) {
  dir.create(path, recursive = TRUE, showWarnings = FALSE)
  copied <- file.copy(
    file.path(fetched$dir, fetched$top),
    path,
    recursive = TRUE
  )
  if (!all(copied)) {
    cli::cli_abort(
      "Could not copy {.path {fetched$top[!copied]}} into {.path {path}}. A very long path or a file another program has open can cause this."
    )
  }
  if (!is.null(fetched$manifest)) {
    apply_template_manifest(path, fetched$manifest, name)
  }
  unlink(file.path(path, "template.yml"))
  suppressMessages(git.init(path, branch = fetched$branch))
  commit_template(
    path,
    paste0(
      "Start ",
      name,
      " from template ",
      tpl$label,
      "\n\nTemplate commit: ",
      fetched$commit_id
    )
  )
  invisible(path)
}

# GitHub's route: the server makes the new repository from the template, then
# the folder on this computer is downloaded and adapted with a second commit.
# Failures after GitHub has made the repository are returned, not thrown, so the
# caller can keep the folder (once it exists) and say how to recover.
template_start_native <- function(
  tpl,
  ctx,
  name,
  path,
  group,
  visibility,
  push,
  fetched
) {
  project <- template_generate(
    ctx,
    template_project_path(tpl$url),
    name,
    group,
    visibility
  )
  cli::cli_alert_success(
    "Created {.field {project$project}} on {.field {project$host}} from template {.field {tpl$label}}: {.url {project$url}}"
  )
  adapted <- FALSE
  cloned <- FALSE
  err <- tryCatch(
    {
      clone_when_ready(project$clone_url, path)
      cloned <- TRUE
      refuse_symlinks(path)
      if (!is.null(fetched$manifest)) {
        apply_template_manifest(path, fetched$manifest, name)
        unlink(file.path(path, "template.yml"))
        commit_template(path, paste0("Adapt template for ", name))
        adapted <- TRUE
      }
      if (isTRUE(push)) {
        git.push(repo = path)
      }
      NULL
    },
    error = \(e) e
  )
  if (!is.null(err) && cloned) {
    cli::cli_alert_warning(
      "The project {.url {project$url}} was created on the server and downloaded, but finishing it failed. Your folder was kept in {.path {path}}."
    )
    cli::cli_alert_info(
      "Fix the problem below, then finish by hand, for example with {.code git.push(repo = \"{path}\")}."
    )
  } else if (!is.null(err)) {
    cli::cli_alert_warning(
      "The project {.url {project$url}} was created on the server, but it could not be downloaded."
    )
    cli::cli_alert_info(
      "Download it with {.code git.clone(\"{project$clone_url}\")} (the template's {.file template.yml} rules are not applied that way), or delete it with {.code git.project_delete(\"{project$project}\", host = \"{project$host}\")} and run this again."
    )
  }
  list(project = project, adapted = adapted, kept = cloned, error = err)
}

# Stage everything and commit. easygit never stages files that look like
# secrets, and that includes placeholders such as `.Renviron.example`, which a
# template ships on purpose. Those are staged by name; a real `.Renviron` is
# still left out, with a warning.
commit_template <- function(path, message) {
  files <- list.files(path, recursive = TRUE, all.files = TRUE, no.. = TRUE)
  files <- files[!startsWith(files, ".git/")]
  placeholders <- intersect(
    files[grepl("[.](example|sample|template)$", files)],
    risky_files(files)
  )
  if (length(placeholders)) {
    suppressWarnings(suppressMessages(
      git.stage(placeholders, allow_risky = TRUE, repo = path)
    ))
  }
  suppressMessages(git.stage(repo = path))
  if (nrow(gert::git_status(staged = TRUE, repo = path)) == 0) {
    cli::cli_abort(c(
      "Nothing in the template could be committed.",
      "i" = "Every file looked like a secret (such as {.file .Renviron} or a key), and easygit never commits those."
    ))
  }
  git.commit(message, repo = path)
}

# "acme/base" from "https://github.com/acme/base.git".
template_project_path <- function(url) {
  sub("[.]git$", "", sub("^https?://[^/]+/", "", url))
}

# Decide between downloading the template and GitHub's own "generate". `auto`
# uses GitHub's route only when everything it needs is in place; `native` says
# what is missing; `clone` never uses it.
choose_template_method <- function(
  method,
  provider,
  host,
  template_host,
  is_template,
  create,
  visibility,
  call = rlang::caller_env()
) {
  if (method == "clone") {
    return("clone")
  }
  unmet <- c(
    if (!isTRUE(create)) {
      "{.code create = TRUE} is needed, because GitHub makes the new repository on the server."
    },
    if (!identical(provider, "github")) {
      "the template has to be on GitHub."
    },
    if (!isTRUE(is_template)) {
      "the template has to be marked as a template repository on GitHub (Settings, General, Template repository)."
    },
    if (!identical(tolower(host %||% ""), tolower(template_host %||% NA))) {
      "the new project has to be on the same server as the template."
    },
    if (visibility == "internal") {
      "GitHub's generate route cannot make an {.val internal} project. Use {.code method = \"clone\"}."
    }
  )
  if (length(unmet) == 0) {
    return("native")
  }
  if (method == "native") {
    cli::cli_abort(
      c(
        "GitHub's own template route cannot be used here.",
        "x" = unmet[[1]]
      ),
      call = call
    )
  }
  "clone"
}

# Ask GitHub to make a repository from a template repository.
template_generate <- function(ctx, template_project, name, group, visibility) {
  owner <- group %||% pick(api_call(ctx, "/user"), "login")
  rec <- api_call(
    ctx,
    paste0("/repos/", template_project, "/generate"),
    method = "POST",
    body = list(
      owner = owner,
      name = name,
      description = "",
      private = visibility == "private",
      include_all_branches = FALSE
    )
  )
  project_row(ctx, rec)
}

# A repository GitHub has just generated can take a few seconds to become
# downloadable, so try a few times before giving up.
clone_when_ready <- function(url, path, tries = 6L) {
  last <- ""
  for (i in seq_len(tries)) {
    failure <- tryCatch(
      {
        gert_clone(url = url, path = path, verbose = FALSE)
        NULL
      },
      error = \(e) conditionMessage(e)
    )
    if (is.null(failure)) {
      return(invisible(path))
    }
    last <- failure
    if (dir.exists(path)) {
      unlink(
        list.files(path, all.files = TRUE, no.. = TRUE, full.names = TRUE),
        recursive = TRUE,
        force = TRUE
      )
    }
    if (i < tries) {
      Sys.sleep(getOption("easygit.template_wait", 2))
    }
  }
  cli::cli_abort(c(
    "GitHub is still preparing {.url {url}}, so it could not be downloaded yet.",
    "x" = "{last}",
    "i" = "Wait a minute, then run {.code git.clone(\"{url}\")} to get it."
  ))
}

# A project name ends up in file names and in R source, so it is kept plain.
check_template_name <- function(name, call = rlang::caller_env()) {
  ok <- is.character(name) &&
    length(name) == 1 &&
    !is.na(name) &&
    grepl("^[A-Za-z0-9][A-Za-z0-9._-]{0,99}$", name)
  if (!ok) {
    cli::cli_abort(
      c(
        "{.arg name} is not a usable project name.",
        "i" = "Use letters, digits, {.code .}, {.code _} and {.code -}, start with a letter or digit, and keep it under 100 characters.",
        "i" = "For example {.code git.template_new(\"base\", \"analysis-2026\")}."
      ),
      call = call
    )
  }
  invisible(name)
}

# A bare word is a template's name in the configured source. Anything with a
# slash, colon or @ is a "group/name" path, a web or SSH address, or a folder.
resolve_template <- function(
  template,
  source = NULL,
  host = NULL,
  call = rlang::caller_env()
) {
  url <- if (grepl("[/\\\\:@]", template)) {
    host <- host %||%
      tryCatch(
        parse_template_source(source, NULL, call = call)$host,
        error = \(e) NULL
      )
    expand_shorthand(template, host, call = call)
  } else {
    src <- parse_template_source(source, host, call = call)
    server <- clean_host(
      src$host %||% pick_auth_host(only_signed_in = TRUE, call = call)
    )
    paste0("https://", server, "/", src$path, "/", template, ".git")
  }
  list(
    url = url,
    label = template,
    host = if (grepl("^https?://", url)) {
      clean_host(sub("^https?://([^/]+)/.*$", "\\1", url))
    } else {
      NA_character_
    }
  )
}
