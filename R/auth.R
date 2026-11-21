#' Sign in to GitHub or GitLab
#'
#' `git.auth()` walks you through connecting R to GitHub, GitLab, or an
#' enterprise / self-hosted server, without leaving the console. `git.auth_status()`
#' checks what is set up, and `git.auth_remove()` signs you out.
#'
#' @section How it works:
#' For web (HTTPS) addresses you use a *personal access token*: a long
#' password-like string that you create on the website. `git.auth()` opens the
#' right page with the right options pre-selected, then stores the token in
#' your operating system's credential manager (Windows Credential Manager,
#' macOS Keychain, or a Linux keyring) through Git's own credential system.
#' That means the token is shared with every Git tool on your computer, and
#' it is **never** written to your project, printed to the console, or saved in
#' your R history. The token prompt is hidden input; you cannot pass a token as
#' a function argument on purpose.
#'
#' easygit also reuses credentials you already have: tokens stored by Git
#' Credential Manager, `gh`/`glab`, `usethis::create_github_token()`, or
#' environment variables (`GITHUB_PAT`, `GITHUB_TOKEN`, `GH_TOKEN`,
#' `GITLAB_PAT`, `GITLAB_TOKEN`).
#'
#' For SSH, `git.auth(method = "ssh")` finds your public key and tells you
#' where to paste it.
#'
#' Non-interactive use (CI, scheduled jobs): set one of the environment
#' variables above instead of calling `git.auth()`.
#'
#' @param host Server name, such as `"github.com"`, `"gitlab.com"` or
#'   `"git.mycompany.com"`. Leave it out and easygit uses the server of the
#'   current project's remote; if the project has none (or you want a
#'   different server) it shows a list of the servers it knows about,
#'   including GitHub and GitLab, and lets you choose or type another.
#' @param method `"https"` (token, the default and easiest) or `"ssh"`.
#' @param check If `TRUE`, ask the provider whether the credential works. This
#'   makes one small web request per host.
#' @param confirm Set to `FALSE` to skip the confirmation question.
#'
#' @return `git.auth_status()` returns a tibble with one row per host:
#'   `host`, `provider`, `credential` (is a token available?), `source` (where
#'   it was found), `valid` (`TRUE`/`FALSE`/`NA` if not checked or offline),
#'   `user` (the account name the provider reports) and `ssh_key`. Secrets are
#'   never included. `git.auth()` and `git.auth_remove()` return the host
#'   invisibly.
#' @family authentication
#' @export
#' @examples
#' \dontrun{
#' git.auth_status()
#' git.auth()                       # GitHub
#' git.auth("gitlab.com")
#' git.auth("git.mycompany.com")    # self-hosted
#' git.auth_remove("github.com")
#' }
git.auth <- function(host = NULL, method = c("https", "ssh"), check = TRUE) {
  method <- rlang::arg_match(method)

  if (!is_interactive()) {
    cli::cli_abort(c(
      "Signing in needs a person at the keyboard.",
      "i" = "In scripts, CI or scheduled jobs, set {.envvar GITHUB_PAT} (GitHub) or {.envvar GITLAB_PAT} (GitLab) to a personal access token instead.",
      "i" = "Then check with {.code git.auth_status()}."
    ))
  }
  host <- if (is.null(host)) pick_auth_host() else clean_host(host)
  provider <- resolve_provider(host, probe = isTRUE(check))

  cli::cli_h1("Sign in to {host}")
  if (method == "ssh") {
    guide_ssh(host, provider)
    return(invisible(host))
  }

  existing <- auth_token(host)
  if (!is.null(existing)) {
    cli::cli_alert_info("Found an existing credential ({existing$source}).")
    if (isTRUE(check)) {
      who <- api_user(host, provider, existing$token)
      if (isTRUE(who$ok)) {
        cli::cli_alert_success("It works: signed in to {host} as {.strong {who$user}}.")
        if (!ask_yes_no("Replace it with a new token anyway?")) {
          return(invisible(host))
        }
      } else if (isFALSE(who$ok)) {
        cli::cli_alert_warning("{host} rejected it (it may be expired or revoked). Let's make a new one.")
      } else {
        cli::cli_alert_info("Could not reach {host} to test it (are you offline?).")
        if (!ask_yes_no("Replace it with a new token anyway?")) {
          return(invisible(host))
        }
      }
    } else if (!ask_yes_no("Replace it with a new token anyway?")) {
      return(invisible(host))
    }
  }

  url <- token_page(host, provider)
  cli::cli_text("easygit signs in with a {.strong personal access token}: a long, password-like code you create on {host}. It is stored in your computer's credential manager, not in your project or R history.")
  cli::cli_bullets(c(
    "1" = "Open the token page and create a token.",
    "2" = "Tick these permissions: {.field {token_scopes(provider)}}.",
    "3" = "Copy the token, then paste it when R asks. (Typing is hidden.)"
  ))
  if (is.na(url)) {
    cli::cli_alert_info("Create a token in your account settings on {.url https://{host}}.")
  } else if (ask_yes_no("Open the token page in your browser now?")) {
    browse_url(url)
  } else {
    cli::cli_alert_info("Open this yourself: {.url {url}}")
  }

  ensure_credential_helper()
  tryCatch(
    store_credential(host),
    error = function(e) {
      cli::cli_abort(c(
        "Could not store the credential.",
        "x" = "{conditionMessage(e)}",
        "i" = "Is a Git credential helper configured? See {.url https://git-scm.com/doc/credential-helpers}."
      ))
    }
  )

  fresh <- auth_token(host)
  if (isTRUE(check) && !is.null(fresh)) {
    who <- api_user(host, provider, fresh$token)
    if (isTRUE(who$ok)) {
      cli::cli_alert_success("All set: signed in to {host} as {.strong {who$user}}.")
    } else if (isFALSE(who$ok)) {
      cli::cli_alert_danger("{host} did not accept that token. Check the permissions and try {.code git.auth(\"{host}\")} again.")
    } else {
      cli::cli_alert_info("Saved, but {host} could not be reached to test it.")
    }
  } else if (!is.null(fresh)) {
    cli::cli_alert_success("Saved a credential for {host}.")
  }
  invisible(host)
}

#' @rdname git.auth
#' @export
git.auth_status <- function(host = NULL, check = TRUE) {
  hosts <- if (is.null(host)) {
    unique(c("github.com", "gitlab.com", repo_hosts(), names(getOption("easygit.providers", character())),
      getOption("easygit.hosts")))
  } else {
    clean_host(host)
  }
  has_ssh <- length(ssh_public_keys()) > 0
  rows <- lapply(hosts, function(h) {
    tok <- auth_token(h)
    provider <- resolve_provider(h, probe = !is.null(tok) && isTRUE(check))
    valid <- NA
    user <- NA_character_
    if (!is.null(tok) && isTRUE(check)) {
      who <- api_user(h, provider, tok$token)
      valid <- who$ok
      user <- who$user
    }
    tibble::tibble(
      host = h,
      provider = provider,
      credential = !is.null(tok),
      source = if (is.null(tok)) NA_character_ else tok$source,
      valid = valid,
      user = user,
      ssh_key = has_ssh
    )
  })
  out <- do.call(rbind, rows)
  structure(out, class = c("easygit_auth", class(out)), helper = current_credential_helper())
}

#' @export
print.easygit_auth <- function(x, ...) {
  for (i in seq_len(nrow(x))) {
    host <- x$host[i]
    if (!x$credential[i]) {
      cli::cat_line(cli::format_inline("{cli::col_silver(cli::symbol$line)} {.strong {host}}: no credential. Run {.code git.auth(\"{host}\")}."))
    } else if (isTRUE(x$valid[i])) {
      cli::cat_line(cli::format_inline("{cli::col_green(cli::symbol$tick)} {.strong {host}}: signed in as {.strong {x$user[i]}} ({x$source[i]})"))
    } else if (isFALSE(x$valid[i])) {
      cli::cat_line(cli::format_inline("{cli::col_red(cli::symbol$cross)} {.strong {host}}: credential found ({x$source[i]}) but the server rejected it. Run {.code git.auth(\"{host}\")}."))
    } else {
      cli::cat_line(cli::format_inline("{cli::col_yellow(cli::symbol$warning)} {.strong {host}}: credential found ({x$source[i]}), not verified."))
    }
  }
  helper <- attr(x, "helper")
  if (length(helper) == 0) {
    cli::cat_line(cli::format_inline(
      "{cli::col_yellow(cli::symbol$warning)} No credential storage is configured on this computer, so a token cannot be saved. {.code git.auth()} will set one up."
    ))
  } else {
    cli::cat_line(cli::format_inline("{cli::symbol$info} Credential storage: {.field {helper[1]}}"))
  }
  if (any(x$ssh_key)) {
    cli::cat_line(cli::format_inline("{cli::symbol$info} An SSH key exists on this computer (used for {.field git@} addresses)."))
  }
  invisible(x)
}

#' @rdname git.auth
#' @export
git.auth_remove <- function(host = NULL, confirm = TRUE) {
  host <- if (is.null(host)) pick_auth_host(only_signed_in = TRUE) else clean_host(host)
  tok <- auth_token(host)
  if (is.null(tok)) {
    cli::cli_alert_info("No credential found for {host}. Nothing to remove.")
    return(invisible(host))
  }
  if (grepl("^environment variable", tok$source)) {
    cli::cli_abort(c(
      "The credential for {host} comes from an {tok$source}.",
      "i" = "easygit cannot unset environment variables. Remove it from your {.file .Renviron} (or wherever you set it)."
    ))
  }
  confirm_action(
    what = paste0("remove the saved sign-in for ", host, " from your computer's credential manager (this affects every Git tool, not just R)"),
    confirm = confirm
  )
  tryCatch(
    remove_credential(host),
    error = function(e) cli::cli_abort(c("Could not remove the credential.", "x" = "{conditionMessage(e)}"))
  )
  cli::cli_alert_success("Removed the saved credential for {host}. It remains valid on the website until you delete the token there.")
  invisible(host)
}

# Internals --------------------------------------------------------------------

# Which server do you mean? Use the project's own remote when it is
# unambiguous; otherwise offer the servers easygit knows about.
pick_auth_host <- function(only_signed_in = FALSE, call = rlang::caller_env()) {
  from_repo <- repo_hosts()
  if (length(from_repo) == 1 && !only_signed_in) {
    cli::cli_alert_info("Using {.field {from_repo}}, the server of this project's remote.")
    return(from_repo)
  }
  known <- unique(c(from_repo, "github.com", "gitlab.com", names(getOption("easygit.providers", character())),
    getOption("easygit.hosts")))
  if (only_signed_in) {
    known <- known[vapply(known, function(h) !is.null(auth_token(h)), logical(1))]
    if (length(known) == 0) {
      cli::cli_abort("You are not signed in to any server easygit knows about.", call = call)
    }
    if (length(known) == 1) {
      return(known)
    }
  }
  options <- c(known, "Another server...")
  n <- choose_option("Which server?", options, call = call)
  if (n <= length(known)) {
    return(known[n])
  }
  other <- clean_host(read_answer("Server name (for example git.mycompany.com): "))
  if (!nzchar(other)) {
    cli::cli_abort("Cancelled. Nothing was changed.", call = call)
  }
  other
}

clean_host <- function(host) {
  host <- tolower(trimws(host))
  host <- sub("^[a-z]+://", "", host)
  host <- sub("^[^@/]*@", "", host)
  sub("[:/].*$", "", host)
}

host_from_url <- function(url) {
  if (is.na(url) || !nzchar(url)) return(NA_character_)
  clean_host(url)
}

provider_for <- function(host) {
  if (grepl("github", host, fixed = TRUE)) {
    "github"
  } else if (grepl("gitlab", host, fixed = TRUE)) {
    "gitlab"
  } else {
    "other"
  }
}

repo_hosts <- function() {
  root <- tryCatch(gert::git_find("."), error = function(e) NULL)
  if (is.null(root)) return(character())
  remotes <- tryCatch(gert::git_remote_list(repo = root), error = function(e) NULL)
  if (is.null(remotes) || nrow(remotes) == 0) return(character())
  hosts <- vapply(remotes$url, host_from_url, character(1), USE.NAMES = FALSE)
  unique(hosts[!is.na(hosts) & grepl("[.]", hosts)])
}

token_env_vars <- function(provider) {
  switch(provider,
    github = c("GITHUB_PAT", "GITHUB_TOKEN", "GH_TOKEN"),
    gitlab = c("GITLAB_PAT", "GITLAB_TOKEN"),
    c("GIT_TOKEN")
  )
}

token_page <- function(host, provider) {
  switch(provider,
    github = paste0("https://", host, "/settings/tokens/new?scopes=repo,workflow,read:org&description=easygit"),
    gitlab = paste0("https://", host, "/-/user_settings/personal_access_tokens?name=easygit&scopes=api,read_repository,write_repository"),
    NA_character_
  )
}

token_scopes <- function(provider) {
  switch(provider,
    github = "repo, workflow, read:org",
    gitlab = "api, read_repository, write_repository",
    "read and write access to repositories"
  )
}

browse_url <- function(url) {
  utils::browseURL(url)
}

# The one place a secret is read. Returns list(token, source) or NULL. Callers
# must never print `token`.
auth_token <- function(host) {
  provider <- provider_for(host)
  if (provider == "gitlab" || host %in% c("github.com", "www.github.com")) {
    for (v in token_env_vars(provider)) {
      val <- Sys.getenv(v, "")
      if (nzchar(val)) {
        return(list(token = val, source = paste0("environment variable ", v)))
      }
    }
  }
  cred <- stored_credential(host)
  if (!is.null(cred) && !is.null(cred$password) && nzchar(cred$password)) {
    return(list(token = cred$password, source = "Git credential manager"))
  }
  NULL
}

# Where does Git keep credentials? Windows (Git Credential Manager) and macOS
# (Keychain) ship a helper. Linux, including most Posit Workbench servers, often
# has none, and without one there is nowhere to put a token.
current_credential_helper <- function() {
  res <- tryCatch(
    git_cli(c("config", "--get-all", "credential.helper"), getwd(), ok_fail = TRUE),
    error = function(e) NULL
  )
  if (is.null(res)) {
    return(character())
  }
  helpers <- trimws(strsplit(res$stdout, "\n", fixed = TRUE)[[1]])
  helpers[nzchar(helpers)]
}

set_credential_helper <- function(value) {
  gert::git_config_global_set("credential.helper", value)
  invisible(value)
}

# Make sure there is somewhere to store a token, asking the person to choose
# when there is not.
ensure_credential_helper <- function(windows = .Platform$OS.type == "windows",
                                     call = rlang::caller_env()) {
  helper <- current_credential_helper()
  if (length(helper)) {
    return(invisible(helper))
  }
  cli::cli_alert_warning("This computer has no place set up to keep sign-in tokens.")
  if (windows) {
    cli::cli_abort(c(
      "Git for Windows normally includes the Git Credential Manager, but it is not configured here.",
      "i" = "Reinstall Git from {.url https://git-scm.com/downloads} (keep the Credential Manager option ticked), restart R, and run {.code git.auth()} again."
    ), call = call)
  }
  cli::cli_text("This is normal on Linux servers, including Posit Workbench. Choose where easygit should keep your token:")
  options <- c(
    "Remember it in memory for 8 hours (safest; you sign in again afterwards)",
    "Save it in a file in my home folder (survives restarts, but the file is not encrypted)",
    "Neither: I will use an environment variable or SSH instead"
  )
  n <- choose_option("Where should the token be kept?", options, call = call)
  if (n == 1) {
    set_credential_helper("cache --timeout=28800")
    cli::cli_alert_success("Tokens will be remembered in memory for 8 hours.")
  } else if (n == 2) {
    confirm_action(
      what = "save your token in plain text in a file in your home folder (~/.git-credentials). Anyone who can read your files, or a backup of them, could use it",
      call = call
    )
    set_credential_helper("store")
    cli::cli_alert_success("Tokens will be saved in {.file ~/.git-credentials}. Revoke a token on the website if it is ever exposed.")
  } else {
    cli::cli_abort(c(
      "No credential storage was set up, so nothing was saved.",
      "i" = "For API features (CI, merge requests) set {.envvar GITHUB_PAT} or {.envvar GITLAB_PAT} in {.file ~/.Renviron} ({.code usethis::edit_r_environ()}), then restart R.",
      "i" = "For pushing and pulling, SSH keys also work: {.code git.auth(method = \"ssh\")}."
    ), call = call)
  }
  invisible(current_credential_helper())
}

# gitcreds prompts for the token with hidden input and hands it to Git's own
# credential helper. Wrapped so tests never touch a real credential store.
store_credential <- function(host) {
  withr::with_envvar(
    c(GCM_INTERACTIVE = "never"),
    gitcreds::gitcreds_set(paste0("https://", host))
  )
  invisible(TRUE)
}

remove_credential <- function(host) {
  withr::with_envvar(
    c(GCM_INTERACTIVE = "never"),
    gitcreds::gitcreds_delete(paste0("https://", host))
  )
  invisible(TRUE)
}

stored_credential <- function(host) {
  withr::with_envvar(
    c(GCM_INTERACTIVE = "never", GIT_TERMINAL_PROMPT = "0"),
    tryCatch(
      suppressMessages(gitcreds::gitcreds_get(paste0("https://", host), use_cache = FALSE, set_cache = FALSE)),
      error = function(e) NULL
    )
  )
}

api_base <- function(host, provider) {
  if (provider == "github") {
    if (host %in% c("github.com", "www.github.com")) "https://api.github.com" else paste0("https://", host, "/api/v3")
  } else if (provider == "gitlab") {
    paste0("https://", host, "/api/v4")
  } else {
    NA_character_
  }
}

# Ask the provider who this token belongs to. Returns list(ok, user) where ok is
# TRUE (valid), FALSE (rejected) or NA (could not tell).
api_user <- function(host, provider, token) {
  base <- api_base(host, provider)
  if (is.na(base)) {
    return(list(ok = NA, user = NA_character_))
  }
  req <- httr2::request(paste0(base, "/user"))
  req <- if (provider == "github") {
    httr2::req_headers(req, Authorization = paste("Bearer", token), Accept = "application/vnd.github+json")
  } else {
    httr2::req_headers(req, `PRIVATE-TOKEN` = token)
  }
  req <- httr2::req_error(httr2::req_timeout(req, 10), is_error = function(resp) FALSE)
  resp <- tryCatch(httr2::req_perform(req), error = function(e) NULL)
  if (is.null(resp)) {
    return(list(ok = NA, user = NA_character_))
  }
  status <- httr2::resp_status(resp)
  if (status == 200) {
    body <- tryCatch(httr2::resp_body_json(resp), error = function(e) list())
    user <- body$login %||% body$username %||% NA_character_
    list(ok = TRUE, user = user)
  } else if (status %in% c(401, 403)) {
    list(ok = FALSE, user = NA_character_)
  } else {
    list(ok = NA, user = NA_character_)
  }
}

ssh_public_keys <- function() {
  dir <- file.path(path.expand("~"), ".ssh")
  if (!dir.exists(dir)) return(character())
  list.files(dir, pattern = "^id_.*[.]pub$", full.names = TRUE)
}

guide_ssh <- function(host, provider) {
  keys <- ssh_public_keys()
  page <- switch(provider,
    github = paste0("https://", host, "/settings/ssh/new"),
    gitlab = paste0("https://", host, "/-/user_settings/ssh_keys"),
    NA_character_
  )
  if (length(keys) == 0) {
    cli::cli_alert_warning("No SSH key found in {.path ~/.ssh}.")
    cli::cli_bullets(c(
      "i" = "Create one without a terminal with {.code credentials::ssh_setup_github()} (for GitHub).",
      "i" = "In RStudio: {.emph Tools > Global Options > Git/SVN > Create SSH Key}.",
      "i" = "Then run {.code git.auth(\"{host}\", method = \"ssh\")} again."
    ))
    return(invisible(NULL))
  }
  key <- keys[1]
  cli::cli_alert_success("Found an SSH key: {.file {key}}")
  cli::cli_text("Add this {.emph public} key to your {host} account (it is safe to share; never share the file without {.code .pub}):")
  cli::cat_line()
  cli::cat_line(readLines(key, warn = FALSE))
  cli::cat_line()
  if (!is.na(page)) {
    if (ask_yes_no("Open the page where you paste it?")) {
      browse_url(page)
    } else {
      cli::cli_alert_info("Open {.url {page}} and paste the key above.")
    }
  }
  cli::cli_alert_info("Then use SSH addresses such as {.val git@{host}:user/repo.git} for your remotes.")
  invisible(key)
}
