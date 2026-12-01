#' Create, find and delete groups and subgroups
#'
#' A **group** (GitLab) holds projects and other groups, so a team can arrange
#' its work as `lab/team/analysis` without everything sitting in one flat list.
#' A group inside another group is a **subgroup**. These commands manage them
#' without opening a web page.
#'
#' * `git.group_new()` creates a group, or a subgroup when you name a `parent`.
#' * `git.group_list()` lists the groups you belong to, or the subgroups of one.
#' * `git.group_delete()` permanently deletes a group **and every project and
#'   subgroup inside it**. It asks twice and makes you type the group's path.
#'
#' Put a project in a group or subgroup with
#' `git.project_new("name", group = "lab/team")`.
#'
#' @section GitHub:
#' GitHub has no subgroups. Its **organizations** are one level deep, and
#' github.com does not let a program create or delete one: that is done on the
#' website (`https://github.com/organizations/plan`). So:
#'
#' * `git.group_list()` works on GitHub and lists the organizations you belong
#'   to, which is what you give as `group` to `git.project_new()`.
#' * `git.group_new()` and `git.group_delete()` stop on GitHub and say what to
#'   do instead. The nearest GitHub idea to a subgroup is a nested *team* inside
#'   an organization. A team groups people and the access they have, not
#'   repositories, so easygit does not treat it as the same thing.
#'
#' @section Permissions:
#' Creating a subgroup needs the Maintainer or Owner role on the parent group.
#' Creating a top-level group is often limited to administrators, depending on
#' the server's settings. Deleting needs the Owner role. The token needs the
#' `api` permission. When the server refuses, easygit says which of these it
#' probably was.
#'
#' @param name Name of the new group, as people will read it. A web-safe `path`
#'   is made from it (`"Field Team"` becomes `field-team`) unless you give one.
#' @param parent Path of the group to create the subgroup in, such as `"lab"`
#'   or `"lab/team"`. Leave it out to create a top-level group.
#' @param description One line saying what the group is for.
#' @param visibility `"private"` (the default), `"internal"` (anyone with an
#'   account on this server) or `"public"`. A subgroup cannot be more visible
#'   than its parent.
#' @param path The group's address segment. Leave it out to derive it from
#'   `name`.
#' @param group For `git.group_delete()`: the group's full path, such as
#'   `"lab/team"`.
#' @param search Only list groups whose name or path contains this.
#' @param n How many to list.
#' @param host Server name, for example `"git.mycompany.com"`.
#' @param confirm Set to `FALSE` to skip the confirmation question (scripts).
#'
#' @return `git.group_new()` invisibly returns a one-row tibble: `provider`,
#'   `host`, `group` (the full path), `name`, `visibility`, `url`, `id` and the
#'   server's full record in `raw`. `git.group_list()` returns a tibble with one
#'   row per group. `git.group_delete()` invisibly returns `TRUE`.
#' @family provider
#' @export
#' @examples
#' \dontrun{
#' git.group_list(host = "git.mycompany.com")
#'
#' # A subgroup, then a project inside it
#' git.group_new("Field Team", parent = "lab", host = "git.mycompany.com")
#' git.project_new("survey-2026", group = "lab/field-team",
#'                 host = "git.mycompany.com", push = TRUE)
#'
#' git.group_list(parent = "lab", host = "git.mycompany.com")
#' git.group_delete("lab/field-team", host = "git.mycompany.com")
#' }
git.group_new <- function(
  name,
  parent = NULL,
  description = "",
  visibility = c("private", "internal", "public"),
  path = NULL,
  host = NULL,
  confirm = TRUE
) {
  visibility <- rlang::arg_match(visibility)
  if (missing(name)) {
    name <- NULL
  }
  check_group_name(name)
  check_text(description, "description")
  ctx <- server_context(host)
  github_cannot(ctx, "create")
  path <- path %||% group_slug(name)
  if (!nzchar(path)) {
    cli::cli_abort(
      c(
        "Could not make a web address from {.val {name}}.",
        "i" = "Give one with {.arg path}, for example {.code path = \"field-team\"}."
      )
    )
  }
  parent_rec <- if (!is.null(parent)) group_record(ctx, parent)
  kind <- if (is.null(parent)) "group" else "subgroup"
  where <- if (is.null(parent)) {
    paste0(" on ", ctx$host)
  } else {
    paste0(" inside ", pick(parent_rec, "full_path"), " on ", ctx$host)
  }
  confirm_action(
    what = paste0(
      "create a ",
      visibility,
      " ",
      kind,
      " called '",
      name,
      "' (address: ",
      path,
      ")",
      where,
      switch(
        visibility,
        public = ". Anyone on the internet will be able to see it",
        internal = ". Everyone with an account on this server will be able to see it",
        ""
      )
    ),
    confirm = confirm
  )

  body <- list(
    name = name,
    path = path,
    description = description,
    visibility = visibility
  )
  if (!is.null(parent_rec)) {
    body$parent_id <- pick(parent_rec, "id")
  }
  rec <- tryCatch(
    api_call(ctx, "/groups", method = "POST", body = body),
    error = function(e) {
      cli::cli_abort(
        c(
          "{ctx$host} would not create the {kind}.",
          "i" = "A subgroup needs the Maintainer or Owner role on its parent. A top-level group is often limited to administrators.",
          "i" = "A subgroup also cannot be more visible than its parent, and its path must be unused there."
        ),
        parent = e
      )
    }
  )
  out <- group_row(ctx, rec)
  cli::cli_alert_success(
    "Created {kind} {.field {out$group}} on {.field {ctx$host}}: {.url {out$url}}"
  )
  cli::cli_alert_info(
    "Put a project in it: {.code git.project_new(\"my-project\", group = \"{out$group}\", host = \"{ctx$host}\")}."
  )
  invisible(out)
}

#' @rdname git.group_new
#' @export
git.group_list <- function(
  parent = NULL,
  search = NULL,
  n = 30,
  host = NULL
) {
  ctx <- server_context(host)
  if (ctx$provider == "github") {
    if (!is.null(parent)) {
      cli::cli_abort(
        c(
          "GitHub has no subgroups, so there is nothing inside {.val {parent}} to list.",
          "i" = "Organizations are one level deep. List the projects in one with {.code git.project_list(group = \"{parent}\")}."
        )
      )
    }
    items <- api_list(ctx, "/user/orgs", n = n)
    if (!is.null(search) && length(items)) {
      hay <- tolower(pick_chr(items, "login"))
      items <- items[grepl(tolower(search), hay, fixed = TRUE)]
    }
  } else {
    items <- if (is.null(parent)) {
      api_list(
        ctx,
        "/groups",
        query = list(min_access_level = 10, search = search, order_by = "path"),
        n = n
      )
    } else {
      api_list(
        ctx,
        paste0(
          "/groups/",
          utils::URLencode(parent, reserved = TRUE),
          "/descendant_groups"
        ),
        query = list(search = search, order_by = "path"),
        n = n
      )
    }
  }
  gitlab <- ctx$provider == "gitlab"
  out <- tibble::tibble(
    group = pick_chr(items, if (gitlab) "full_path" else "login"),
    name = pick_chr(items, if (gitlab) "name" else "login"),
    visibility = if (gitlab) {
      pick_chr(items, "visibility")
    } else {
      rep(NA_character_, length(items))
    },
    description = pick_chr(items, "description"),
    url = if (gitlab) {
      pick_chr(items, "web_url")
    } else {
      paste0("https://", ctx$host, "/", pick_chr(items, "login"))
    },
    provider = rep(ctx$provider, length(items)),
    raw = items
  )
  structure(out, class = c("easygit_groups", class(out)), host = ctx$host)
}

#' @export
print.easygit_groups <- function(x, ...) {
  if (nrow(x) == 0) {
    cli::cat_line("No groups found.")
    return(invisible(x))
  }
  width <- min(max(nchar(x$group)), 50L)
  for (i in seq_len(nrow(x))) {
    cli::cat_line(
      format(x$group[i], width = width),
      " ",
      format(if (is.na(x$visibility[i])) "" else x$visibility[i], width = 8),
      if (!is.na(x$description[i]) && nzchar(x$description[i])) {
        cli::col_silver(paste0(" ", substr(x$description[i], 1, 50)))
      }
    )
  }
  invisible(x)
}

#' @rdname git.group_new
#' @export
git.group_delete <- function(group, host = NULL, confirm = TRUE) {
  if (missing(group)) {
    group <- NULL
  }
  check_group_name(group, what = "group path")
  ctx <- server_context(host)
  github_cannot(ctx, "delete")
  rec <- group_record(ctx, group)
  full_path <- pick(rec, "full_path")
  confirm_action(
    what = paste0(
      "PERMANENTLY DELETE the group ",
      full_path,
      " from ",
      ctx$host,
      ", together with every subgroup and project inside it"
    ),
    details = "Copies on other computers are not affected, but the server's copies are gone.",
    level = 2L,
    confirm = confirm
  )
  if (!isFALSE(confirm)) {
    typed <- trimws(read_answer(paste0(
      "Type the group's full path (",
      full_path,
      ") to delete it: "
    )))
    if (!identical(typed, full_path)) {
      cli::cli_abort(
        "That is not the group's path. Canceled. Nothing was changed."
      )
    }
  }
  api_call(
    ctx,
    paste0("/groups/", pick(rec, "id")),
    method = "DELETE"
  )
  cli::cli_alert_success(
    "Deleted {.field {full_path}} from {.field {ctx$host}}."
  )
  cli::cli_alert_info(
    "Some GitLab servers keep deleted groups for a grace period before removing them for good."
  )
  invisible(TRUE)
}

# Helpers ----------------------------------------------------------------------

github_cannot <- function(ctx, action, call = rlang::caller_env()) {
  if (ctx$provider != "github") {
    return(invisible())
  }
  cli::cli_abort(
    c(
      "GitHub organizations cannot be {action}d from R, and GitHub has no subgroups.",
      "i" = if (action == "create") {
        "Create an organization on the website ({.url https://github.com/organizations/plan}), then put projects in it with {.code git.project_new(group = \"<organization>\")}."
      } else {
        "Delete an organization on the website: its {.emph Settings}, then {.emph Danger zone}."
      },
      "i" = "See your organizations with {.code git.group_list()}."
    ),
    call = call
  )
}

# The group's record (id, full path...) from its path, or a clear error.
group_record <- function(ctx, path, call = rlang::caller_env()) {
  tryCatch(
    api_call(ctx, paste0("/groups/", utils::URLencode(path, reserved = TRUE))),
    error = function(e) {
      cli::cli_abort(
        c(
          "Could not find the group {.val {path}} on {.field {ctx$host}}.",
          "i" = "A subgroup is written with slashes, like {.val lab/team}. See the groups you can reach with {.code git.group_list()}."
        ),
        parent = e,
        call = call
      )
    }
  )
}

group_slug <- function(name) {
  slug <- gsub("[^a-z0-9_.-]+", "-", tolower(trimws(name)))
  gsub("^[-_.]+|[-_.]+$", "", slug)
}

group_row <- function(ctx, rec) {
  tibble::tibble(
    provider = ctx$provider,
    host = ctx$host,
    group = pick(rec, "full_path", .default = NA_character_),
    name = pick(rec, "name", .default = NA_character_),
    visibility = pick(rec, "visibility", .default = NA_character_),
    url = pick(rec, "web_url", .default = NA_character_),
    id = pick(rec, "id", .default = NA_real_),
    raw = list(rec)
  )
}

check_group_name <- function(
  name,
  what = "name",
  call = rlang::caller_env()
) {
  if (
    !is.character(name) ||
      length(name) != 1 ||
      is.na(name) ||
      !nzchar(trimws(name))
  ) {
    cli::cli_abort(
      c(
        "A group needs a {what}.",
        "i" = "Try {.code git.group_new(\"Field Team\", parent = \"lab\")}."
      ),
      call = call
    )
  }
  invisible(name)
}
