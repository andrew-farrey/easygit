# Provider API layer: one client that speaks to GitLab (including self-hosted)
# and GitHub (including Enterprise). Everything that touches the network goes
# through api_call(), so tests mock it with httr2::local_mocked_responses().

.provider_cache <- new.env(parent = emptyenv())

#' Tell easygit which kind of server a host is
#'
#' easygit recognizes `github.*` and `gitlab.*` host names automatically. For a
#' server with an unrelated name (for example your university's
#' `git.myuniversity.edu`) it asks the server the first time it is needed. That
#' needs the server to be reachable, so an internal server may need the VPN. If
#' it cannot be reached or does not answer, easygit asks you which kind it is,
#' and `git.provider()` is the same thing as a command.
#'
#' The answer is saved in R's per-user configuration folder
#' (`tools::R_user_dir("easygit", "config")`), so you only do this once per
#' computer. Nothing is added to your `.Rprofile`. Use `"forget"` to remove a
#' host, or `save = FALSE` to last only for the current R session.
#'
#' @param host Server name, such as `"git.mycompany.com"`.
#' @param provider `"gitlab"` or `"github"`, or `"forget"` to remove a saved
#'   answer.
#' @param save Keep the answer for future R sessions. Defaults to `TRUE`.
#'
#' @return Invisibly, the named vector of known hosts.
#' @family authentication
#' @export
#' @examples
#' \dontrun{
#' git.provider("git.mycompany.com", "gitlab")
#' git.provider("git.mycompany.com", "forget")
#' }
git.provider <- function(
  host,
  provider = c("gitlab", "github", "forget"),
  save = TRUE
) {
  provider <- rlang::arg_match(provider)
  host <- clean_host(host)
  session <- getOption("easygit.providers", character())
  saved <- read_saved_registry()

  if (provider == "forget") {
    session <- session[names(session) != host]
    saved <- saved[names(saved) != host]
    options(easygit.providers = session)
    write_saved_registry(saved)
    rm(list = intersect(host, ls(.provider_cache)), envir = .provider_cache)
    cli::cli_alert_success(
      "easygit has forgotten what kind of server {.field {host}} is."
    )
    return(invisible(c(saved, session)))
  }

  session[[host]] <- provider
  options(easygit.providers = session)
  cli::cli_alert_success("{.field {host}} will be treated as {provider}.")
  if (isTRUE(save)) {
    saved[[host]] <- provider
    where <- write_saved_registry(saved)
    cli::cli_alert_info(
      "Saved in {.file {where}}, so you will not need to do this again on this computer."
    )
  } else {
    cli::cli_alert_info("This lasts for the current R session only.")
  }
  invisible(c(saved, session))
}

config_dir <- function() {
  getOption("easygit.config_dir", tools::R_user_dir("easygit", "config"))
}
registry_file <- function() file.path(config_dir(), "providers.csv")

read_saved_registry <- function() {
  file <- registry_file()
  if (!file.exists(file)) {
    return(character())
  }
  d <- tryCatch(
    utils::read.csv(file, stringsAsFactors = FALSE),
    error = function(e) NULL
  )
  if (is.null(d) || !all(c("host", "provider") %in% names(d)) || nrow(d) == 0) {
    return(character())
  }
  stats::setNames(d$provider, d$host)
}

write_saved_registry <- function(reg) {
  file <- registry_file()
  if (length(reg) == 0) {
    unlink(file)
    return(invisible(file))
  }
  dir.create(dirname(file), recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(
    data.frame(host = names(reg), provider = unname(reg)),
    file,
    row.names = FALSE
  )
  invisible(file)
}

# Saved answers, with this session's settings taking precedence.
provider_registry <- function() {
  reg <- read_saved_registry()
  session <- getOption("easygit.providers", character())
  reg[names(session)] <- session
  reg
}

# Heuristic by name, then the user's registry, then a one-off probe.
resolve_provider <- function(host, probe = TRUE) {
  host <- clean_host(host)
  registry <- provider_registry()
  if (host %in% names(registry)) {
    return(unname(registry[[host]]))
  }
  guess <- provider_for(host)
  if (guess != "other") {
    return(guess)
  }
  if (!is.null(.provider_cache[[host]])) {
    return(.provider_cache[[host]])
  }
  if (!probe) {
    return("other")
  }
  found <- probe_provider(host)
  if (found != "other") {
    .provider_cache[[host]] <- found
  }
  found
}

# Why a server cannot be reached at all (no DNS answer, no connection, no TLS),
# or NULL when it answers, even with an error page.
unreachable_reason <- function(host) {
  req <- httr2::request(paste0("https://", host, "/"))
  req <- httr2::req_error(
    httr2::req_timeout(req, 5),
    is_error = function(resp) FALSE
  )
  tryCatch(
    {
      httr2::req_perform(req)
      NULL
    },
    error = function(e) conditionMessage(e)
  )
}

# As resolve_provider(), but when a person is present and the server cannot be
# identified, ask them instead of giving up. A server that does not answer at
# all (usually: off the VPN) is reported as that, not asked about.
resolve_or_ask <- function(host, probe = TRUE, call = rlang::caller_env()) {
  provider <- resolve_provider(host, probe = probe)
  if (provider != "other" || !is_interactive()) {
    return(provider)
  }
  reason <- unreachable_reason(host)
  if (!is.null(reason)) {
    cli::cli_abort(
      c(
        "Could not reach {.field {host}}, so easygit cannot tell what it is.",
        "x" = "{reason}",
        "i" = "If it is an internal server, connect to the VPN and try again.",
        "i" = "Otherwise check the address with {.code git.remote()} and your connection."
      ),
      call = call
    )
  }
  n <- choose_option(
    paste0(
      "easygit reached ",
      host,
      " but could not tell what kind of server it is. Which is it?"
    ),
    c(
      "GitLab (including a university or company GitLab)",
      "GitHub Enterprise",
      "Something else"
    ),
    call = call
  )
  if (n == 3) {
    return("other")
  }
  chosen <- c("gitlab", "github")[n]
  git.provider(host, chosen)
  chosen
}

# Ask the server what it is. Any GitLab answers its API with a JSON "401, sign
# in required", or serves a sign-in page that says GitLab; GitHub Enterprise
# answers /api/v3/. # nolint: commented_code_linter
probe_provider <- function(host) {
  try_get <- function(path) {
    req <- httr2::request(paste0("https://", host, path))
    req <- httr2::req_error(
      httr2::req_timeout(req, 5),
      is_error = function(resp) FALSE
    )
    tryCatch(httr2::req_perform(req), error = function(e) NULL)
  }
  resp <- try_get("/api/v4/version")
  if (
    !is.null(resp) &&
      httr2::resp_status(resp) %in% c(200, 401) &&
      grepl("json", httr2::resp_content_type(resp) %||% "")
  ) {
    return("gitlab")
  }
  # Behind single sign-on the API may redirect to a login page, but GitLab's own
  # sign-in page still names itself.
  resp <- try_get("/users/sign_in")
  if (!is.null(resp) && httr2::resp_status(resp) == 200) {
    page <- tryCatch(httr2::resp_body_string(resp), error = function(e) "")
    if (grepl("gitlab", page, ignore.case = TRUE)) {
      return("gitlab")
    }
  }
  resp <- try_get("/api/v3/")
  if (!is.null(resp) && httr2::resp_status(resp) == 200) {
    return("github")
  }
  "other"
}

# Parse a remote address into host, port and project path.
#   https://host/group/sub/project.git
#   git@host:group/project.git # nolint: commented_code_linter
#   ssh://git@host:2222/group/project
parse_remote_url <- function(url) {
  url <- trimws(url)
  m <- regmatches(
    url,
    regexec("^([a-zA-Z+]+)://([^@/]+@)?([^/:]+)(:[0-9]+)?/(.+)$", url)
  )[[1]]
  if (length(m)) {
    scheme <- tolower(m[2])
    port <- if (scheme %in% c("http", "https") && nzchar(m[5])) {
      sub("^:", "", m[5])
    } else {
      NA_character_
    }
    path <- m[6]
    host <- m[4]
  } else {
    m <- regmatches(url, regexec("^([^@/]+@)?([^:/]+):(.+)$", url))[[1]]
    if (!length(m)) {
      return(NULL)
    }
    scheme <- "ssh"
    host <- m[3]
    port <- NA_character_
    path <- m[4]
  }
  path <- sub("/+$", "", sub("[.]git$", "", path))
  list(host = tolower(host), port = port, path = path, scheme = scheme)
}

# Work out which project the current repository (or `remote`) lives in.
remote_source <- function(
  repo = ".",
  remote = NULL,
  call = rlang::caller_env()
) {
  root <- NULL
  branch <- NA_character_
  if (!is.null(remote) && grepl("://|^[^/ ]+@[^/ ]+:", remote)) {
    url <- remote
    root <- tryCatch(gert::git_find(repo), error = function(e) NULL)
  } else {
    root <- repo_root(repo, call = call)
    remotes <- gert::git_remote_list(repo = root)
    if (nrow(remotes) == 0) {
      cli::cli_abort(
        c(
          "This repository has no remote, so easygit does not know which project to ask.",
          "i" = "Add one with {.code git.remote_add(\"<url>\")}, or point at a project directly with {.arg remote} = \"https://host/group/project\"."
        ),
        call = call
      )
    }
    info <- repo_info(root)
    default <- (if (is.na(info$remote)) NULL else info$remote) %||%
      (if ("origin" %in% remotes$name) "origin" else remotes$name[1])
    name <- remote %||% choose_remote(root, remotes, default)
    if (!name %in% remotes$name) {
      cli::cli_abort(
        "No remote called {.val {name}}. Yours: {.val {remotes$name}}.",
        call = call
      )
    }
    url <- remotes$url[remotes$name == name]
  }
  # Only a remote of *this* repository shares its branch name. A project named
  # by URL is some other project, whose branches we know nothing about.
  if (
    !is.null(root) &&
      !(!is.null(remote) && grepl("://|^[^/ ]+@[^/ ]+:", remote))
  ) {
    branch <- repo_info(root)$branch
  }
  parsed <- parse_remote_url(url)
  if (is.null(parsed)) {
    cli::cli_abort(
      "Could not make sense of the remote address {.val {url}}.",
      call = call
    )
  }
  c(parsed, list(root = root, branch = branch, url = url))
}

.remote_choice <- new.env(parent = emptyenv())

# A project can have remotes on different servers (say origin on an internal
# GitLab and a mirror on GitHub). With one server there is nothing to decide.
# With several: use the remembered choice, else ask, else fall back to the
# branch's own remote and say so.
choose_remote <- function(root, remotes, default) {
  hosts <- vapply(
    remotes$url,
    function(u) {
      p <- parse_remote_url(u)
      if (is.null(p)) NA_character_ else p$host
    },
    character(1),
    USE.NAMES = FALSE
  )
  if (length(unique(stats::na.omit(hosts))) <= 1) {
    return(default)
  }
  key <- normalizePath(root, winslash = "/", mustWork = FALSE)
  chosen <- .remote_choice[[key]]
  if (!is.null(chosen) && chosen %in% remotes$name) {
    return(chosen)
  }
  if (!is_interactive()) {
    cli::cli_alert_info(
      "This project has remotes on several servers. Using {.field {default}}; pass {.arg remote} to choose another."
    )
    return(default)
  }
  labels <- paste0(
    remotes$name,
    "  (",
    hosts,
    " / ",
    vapply(
      hosts,
      function(h) {
        if (is.na(h)) "?" else resolve_provider(h, probe = FALSE)
      },
      character(1)
    ),
    ")"
  )
  n <- choose_option(
    "This project has remotes on more than one server. Which one should easygit use?",
    labels
  )
  .remote_choice[[key]] <- remotes$name[n]
  cli::cli_alert_success(
    "Using {.field {remotes$name[n]}} for this session. Change it with {.code git.remote_use()}."
  )
  remotes$name[n]
}

#' Choose which remote easygit talks to
#'
#' When a project has remotes on more than one server (for example `origin` on
#' your company's GitLab and `github` on GitHub), easygit asks once which one
#' to use for pipelines and merge requests and remembers it for the session.
#' `git.remote_use()` sets or changes that choice directly. You can always
#' override it for a single call with the `remote` argument.
#'
#' With a single remote there is nothing to choose: easygit reads the provider
#' from that remote's address.
#'
#' @param name Remote name, as shown by [git.remote()]. Leave `NULL` to pick
#'   from a list.
#' @param repo Path to the repository.
#'
#' @return The chosen remote name, invisibly.
#' @family provider
#' @export
#' @examples
#' repo <- git.sandbox()
#' git.remote_add("https://gitlab.example.com/team/project.git", repo = repo)
#' git.remote_add("https://github.com/user/project.git", name = "github", repo = repo)
#' git.remote_use("origin", repo = repo)
git.remote_use <- function(name = NULL, repo = ".") {
  root <- repo_root(repo)
  remotes <- gert::git_remote_list(repo = root)
  if (nrow(remotes) == 0) {
    cli::cli_abort(c(
      "This project has no remotes.",
      "i" = "Add one with {.code git.remote_add(\"<url>\")}."
    ))
  }
  if (is.null(name)) {
    labels <- paste0(remotes$name, "  ", remotes$url)
    name <- remotes$name[choose_option(
      "Which remote should easygit use?",
      labels
    )]
  }
  if (!name %in% remotes$name) {
    cli::cli_abort(
      "No remote called {.val {name}}. Yours: {.val {remotes$name}}."
    )
  }
  .remote_choice[[normalizePath(
    root,
    winslash = "/",
    mustWork = FALSE
  )]] <- name
  parsed <- parse_remote_url(remotes$url[remotes$name == name])
  kind <- if (is.null(parsed)) {
    "unknown"
  } else {
    resolve_provider(parsed$host, probe = FALSE)
  }
  cli::cli_alert_success(
    "easygit will use {.field {name}} ({kind}) for this session."
  )
  invisible(name)
}

# Everything an API call needs: where to send it, how to sign it, which project.
provider_context <- function(
  repo = ".",
  remote = NULL,
  call = rlang::caller_env()
) {
  src <- remote_source(repo, remote, call = call)
  provider <- resolve_or_ask(src$host, call = call)
  if (provider == "other") {
    cli::cli_abort(
      c(
        "easygit could not tell whether {.field {src$host}} is GitLab or GitHub.",
        "i" = "If it is an internal server, connect to the VPN and try again.",
        "i" = "Or tell easygit once (it remembers): {.code git.provider(\"{src$host}\", \"gitlab\")}."
      ),
      call = call
    )
  }
  tok <- auth_token(src$host)
  if (is.null(tok)) {
    cli::cli_abort(
      c(
        "You are not signed in to {.field {src$host}}.",
        "i" = "Run {.code git.auth(\"{src$host}\")} first."
      ),
      call = call
    )
  }
  authority <- if (is.na(src$port)) {
    src$host
  } else {
    paste0(src$host, ":", src$port)
  }
  base <- api_base(src$host, provider)
  if (!is.na(src$port)) {
    base <- sub(
      paste0("//", src$host),
      paste0("//", authority),
      base,
      fixed = TRUE
    )
  }
  encoded <- utils::URLencode(src$path, reserved = TRUE)
  c(
    src,
    list(
      provider = provider,
      token = tok$token,
      api = base,
      authority = authority,
      web = paste0("https://", authority, "/", src$path),
      project_id = if (provider == "gitlab") encoded else src$path
    )
  )
}

# One HTTP request to the provider. `endpoint` is relative to the API base.
# as = "json" (default), "text", or "response".
# "gitlab" -> "GitLab", for messages a person reads.
provider_name <- function(provider) {
  c(gitlab = "GitLab", github = "GitHub")[[provider]]
}

api_call <- function(
  ctx,
  endpoint,
  method = "GET",
  query = list(),
  body = NULL,
  as = "json",
  timeout = 30,
  call = rlang::caller_env()
) {
  # Build the query string by hand: httr2::req_url_query() re-parses the URL
  # and turns the %2F in a GitLab project path ("team%2Fproject") back into "/",
  # which makes GitLab answer 404.
  query <- query[!vapply(query, is.null, logical(1))]
  url <- paste0(ctx$api, endpoint)
  if (length(query)) {
    values <- vapply(
      query,
      function(v) utils::URLencode(as.character(v), reserved = TRUE),
      character(1)
    )
    url <- paste0(url, "?", paste0(names(query), "=", values, collapse = "&"))
  }
  req <- httr2::request(url)
  req <- if (ctx$provider == "github") {
    httr2::req_headers(
      req,
      Authorization = paste("Bearer", ctx$token),
      Accept = "application/vnd.github+json",
      `X-GitHub-Api-Version` = "2022-11-28"
    )
  } else {
    httr2::req_headers(req, `PRIVATE-TOKEN` = ctx$token)
  }
  req <- httr2::req_method(req, method)
  if (!is.null(body)) {
    req <- httr2::req_body_json(req, body)
  }
  req <- httr2::req_error(
    httr2::req_timeout(req, timeout),
    is_error = function(resp) FALSE
  )

  resp <- tryCatch(
    httr2::req_perform(req),
    error = function(e) {
      cli::cli_abort(
        c(
          "Could not reach {.field {ctx$host}}.",
          "x" = "{conditionMessage(e)}",
          "i" = "Check your connection or VPN (internal servers often need one)."
        ),
        call = call
      )
    }
  )
  status <- httr2::resp_status(resp)
  if (status >= 400) {
    detail <- tryCatch(
      {
        b <- httr2::resp_body_json(resp)
        paste(
          unlist(b[c("message", "error", "error_description")]),
          collapse = "; "
        )
      },
      error = function(e) ""
    )
    hint <- switch(
      as.character(status),
      "401" = c(
        "i" = "Your token was rejected. Run {.code git.auth(\"{ctx$host}\")} to refresh it."
      ),
      "403" = c(
        "i" = "Your token lacks permission for this. It needs {.field {token_scopes(ctx$provider)}}, and may need SSO authorization for your organization."
      ),
      "404" = c(
        "i" = "Not found, or you do not have access to {.field {ctx$project_id}} (private projects look missing without access)."
      ),
      "429" = c("i" = "Rate limited. Wait a minute and try again."),
      character()
    )
    cli::cli_abort(
      c(
        "{provider_name(ctx$provider)} answered HTTP {status}.",
        "x" = "{detail}",
        hint
      ),
      call = call
    )
  }
  switch(
    as,
    json = if (status == 204 || !httr2::resp_has_body(resp)) {
      list()
    } else {
      httr2::resp_body_json(resp)
    },
    text = httr2::resp_body_string(resp),
    response = resp
  )
}

# Collect up to `n` records from a paginated list endpoint. `key` names the
# field holding the records (GitHub wraps lists, e.g. "workflow_runs").
api_list <- function(
  ctx,
  endpoint,
  query = list(),
  n = 20L,
  key = NULL,
  call = rlang::caller_env()
) {
  per_page <- min(as.integer(n), 100L)
  out <- list()
  page <- 1L
  repeat {
    got <- api_call(
      ctx,
      endpoint,
      query = c(query, list(per_page = per_page, page = page)),
      call = call
    )
    items <- if (is.null(key)) got else got[[key]]
    out <- c(out, items)
    if (length(items) < per_page || length(out) >= n) {
      break
    }
    page <- page + 1L
  }
  utils::head(out, n)
}

# Small helpers for turning JSON lists into tibble columns ---------------------

pick <- function(x, ..., .default = NA) {
  for (k in c(...)) {
    if (is.null(x) || !is.list(x) || is.null(x[[k]])) {
      return(.default)
    }
    x <- x[[k]]
  }
  # null / empty values count as missing
  if (is.null(x) || length(x) == 0) .default else x
}

pick_chr <- function(items, ...) {
  vapply(
    items,
    function(i) as.character(pick(i, ..., .default = NA_character_)),
    character(1)
  )
}
pick_num <- function(items, ...) {
  vapply(
    items,
    function(i) as.numeric(pick(i, ..., .default = NA_real_)),
    numeric(1)
  )
}
pick_lgl <- function(items, ...) {
  vapply(items, function(i) as.logical(pick(i, ..., .default = NA)), logical(1))
}

as_time <- function(x) {
  x <- sub("[.][0-9]+", "", x)
  x <- sub("Z$", "+0000", x)
  x <- sub("([+-][0-9]{2}):([0-9]{2})$", "\\1\\2", x)
  as.POSIXct(x, format = "%Y-%m-%dT%H:%M:%S%z", tz = "UTC")
}

# Collapse each provider's status vocabulary into one.
norm_status <- function(provider, status, conclusion = NA_character_) {
  conclusion <- ifelse(is.na(conclusion), "", conclusion)
  out <- character(length(status))
  for (i in seq_along(status)) {
    s <- status[i]
    cc <- conclusion[i]
    out[i] <- if (provider == "github") {
      if (s == "completed") {
        switch(
          cc,
          success = "success",
          failure = ,
          timed_out = ,
          startup_failure = "failed",
          cancelled = "canceled",
          skipped = ,
          neutral = "skipped",
          "other"
        )
      } else if (s == "in_progress") {
        "running"
      } else if (s %in% c("queued", "waiting", "pending", "requested")) {
        "pending"
      } else {
        "other"
      }
    } else {
      switch(
        s,
        success = "success",
        failed = "failed",
        running = "running",
        pending = ,
        created = ,
        waiting_for_resource = ,
        preparing = ,
        scheduled = ,
        waiting_for_callback = "pending",
        canceled = ,
        canceling = "canceled",
        skipped = "skipped",
        manual = "manual",
        "other"
      )
    }
  }
  out
}

status_symbol <- function(status) {
  vapply(
    status,
    function(s) {
      switch(
        s,
        success = cli::col_green(cli::symbol$tick),
        failed = cli::col_red(cli::symbol$cross),
        running = cli::col_blue(cli::symbol$play),
        pending = cli::col_yellow(cli::symbol$ellipsis),
        canceled = cli::col_silver(cli::symbol$line),
        skipped = cli::col_silver(cli::symbol$line),
        manual = cli::col_yellow(cli::symbol$pointer),
        cli::symbol$bullet
      )
    },
    character(1),
    USE.NAMES = FALSE
  )
}

#' Open the project in your web browser
#'
#' `git.browse()` opens the repository's page on GitHub or GitLab, or a
#' specific part of it.
#'
#' @param what Which page: `"repo"`, `"pipelines"` (CI), `"mrs"` (merge /
#'   pull requests), `"issues"`, `"commits"` (the history of the branch you are
#'   on, with each commit's changes one click away), `"tags"` or `"branch"`
#'   (the files on the branch you are on).
#' @param repo Path to the repository.
#' @param remote Remote name or address. Defaults to the branch's remote.
#'
#' @return The URL, invisibly.
#' @family provider
#' @export
#' @examples
#' \dontrun{
#' git.browse()
#' git.browse("pipelines")
#' }
git.browse <- function(
  what = c("repo", "pipelines", "mrs", "issues", "commits", "tags", "branch"),
  repo = ".",
  remote = NULL
) {
  what <- rlang::arg_match(what)
  src <- remote_source(repo, remote)
  provider <- resolve_provider(src$host)
  authority <- if (is.na(src$port)) {
    src$host
  } else {
    paste0(src$host, ":", src$port)
  }
  base <- paste0("https://", authority, "/", src$path)
  gitlab <- provider == "gitlab"
  url <- switch(
    what,
    repo = base,
    pipelines = paste0(base, if (gitlab) "/-/pipelines" else "/actions"),
    mrs = paste0(base, if (gitlab) "/-/merge_requests" else "/pulls"),
    issues = paste0(base, if (gitlab) "/-/issues" else "/issues"),
    commits = paste0(
      base,
      if (gitlab) "/-/commits/" else "/commits/",
      if (is.na(src$branch)) "" else src$branch
    ),
    tags = paste0(base, if (gitlab) "/-/tags" else "/tags"),
    branch = if (is.na(src$branch)) {
      base
    } else {
      paste0(base, if (gitlab) "/-/tree/" else "/tree/", src$branch)
    }
  )
  cli::cli_alert_info("Opening {.url {url}}")
  browse_url(url)
  invisible(url)
}

#' Show details about the project on GitHub or GitLab
#'
#' @inheritParams git.browse
#'
#' @return A one-row tibble: `provider`, `host`, `project`, `role` (`"ours"`,
#'   `"theirs"` or `"fork"`), `can_push`, `fork_of`, `default_branch`,
#'   `visibility`, `url`, plus the provider's full record in `raw`.
#' @family provider
#' @export
#' @examples
#' \dontrun{
#' git.project()
#' }
git.project <- function(repo = ".", remote = NULL) {
  ctx <- provider_context(repo, remote)
  endpoint <- if (ctx$provider == "github") "/repos/" else "/projects/"
  rec <- api_call(ctx, paste0(endpoint, ctx$project_id))
  rl <- project_role(rec, ctx$provider)
  tibble::tibble(
    provider = ctx$provider,
    host = ctx$host,
    project = ctx$path,
    role = rl$role,
    can_push = rl$can_push,
    fork_of = rl$fork_of,
    default_branch = pick(rec, "default_branch", .default = NA_character_),
    visibility = if (ctx$provider == "github") {
      if (isTRUE(pick(rec, "private"))) "private" else "public"
    } else {
      pick(rec, "visibility", .default = NA_character_)
    },
    url = pick(
      rec,
      if (ctx$provider == "github") "html_url" else "web_url",
      .default = ctx$web
    ),
    raw = list(rec)
  )
}
