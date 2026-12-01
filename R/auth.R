#' Sign in to GitHub or GitLab
#'
#' `git.auth()` checks what is set up for a server, tells you what is missing
#' and why, and fixes only that, without leaving the console. It works for
#' GitHub, GitLab and enterprise or self-hosted servers. `git.auth_check()` shows
#' the same checklist without changing anything, `git.auth_status()` summarizes
#' every server at once, and `git.auth_remove()` signs you out.
#'
#' @section What it checks:
#' * **Git** is installed.
#' * **Your name and email** are set (every commit is signed with them).
#' * **Credential storage** exists, so a token has somewhere to live.
#' * **A token** is available for the server.
#' * **The server accepts it** (one small web request to ask who you are).
#' * **The token's permissions** cover what easygit does: `repo` on GitHub, `api`
#'   on GitLab. Workflows and pushing over HTTPS are mentioned when optional
#'   permissions are missing.
#' * **The token is where push and pull look for it.** `git.push()`,
#'   `git.pull()` and `git.clone()` read Git's credential store, while the API
#'   commands (`git.ci.*`, `git.mr*`, `git.project*`) also accept an environment
#'   variable. A token that only exists as an environment variable passes every
#'   other check and still fails to push, so this one is checked on its own. If it
#'   is missing, `git.auth()` offers to copy the token across.
#'
#' If everything passes, `git.auth()` says so and stops. Otherwise it fixes the
#' missing items in order, then checks again.
#'
#' @section Getting a token:
#' For web (HTTPS) addresses you use a *personal access token*: a long
#' password-like string you create on the website. easygit tries, in order:
#'
#' 1. A token that already exists: in Git's credential store (this includes
#'    sign-ins made through RStudio, GitHub Desktop or `usethis`), or in an
#'    environment variable, used only for the server it belongs to
#'    (`GITHUB_PAT` for github.com, `GITLAB_PAT` for gitlab.com,
#'    `GITLAB_PAT_<HOST>` for another GitLab).
#' 2. On GitHub, a sign-in the GitHub CLI (`gh`) already has. easygit offers to
#'    copy it into Git's credential store, after checking that it works.
#' 3. A new token. For github.com, easygit uses
#'    [usethis::create_github_token()] to open the token page with sensible
#'    permissions. For GitLab and other servers it opens the server's own token
#'    page with the permissions pre-selected.
#'
#' Tokens are kept by Git's credential system (Windows Credential Manager, the
#' macOS Keychain, or whatever helper Git is configured with on Linux), so they
#' are shared with your other Git tools. One token is enough: easygit's API
#' commands (CI, merge requests, projects) read it from the same store that
#' `git.push()` and `git.pull()` use. They are **never** written to your
#' project, printed to the console, or saved in your R history. The token prompt
#' is hidden input, and there is deliberately no way to pass a token as a
#' function argument.
#'
#' @section Keeping the token in `.Renviron`:
#' By default the token goes into Git's credential store, without a question,
#' whenever the computer has one (Windows and macOS always do). If your token
#' already lives in `.Renviron`, `git.auth()` refreshes that line and also fills
#' Git's store, so the two never disagree. Only a computer with no credential
#' store (many Linux servers) is asked where to keep it. If you choose
#' `"renviron"` (or `"both"`), easygit saves the token as a line in your
#' `~/.Renviron` file, which R reads every time it starts, and sets it for the
#' current session too. This is useful where there is no credential store, and
#' for scripts.
#'
#' Things to know:
#' * The line **stays there permanently**, and loads in every R session, until
#'   you overwrite it (run `git.auth()` again) or delete it (`git.auth_remove()`
#'   does this for you). A comment above the line says so.
#' * `.Renviron` is a plain text file. Anyone who can read your files can read
#'   the token. easygit restricts the file's permissions on Linux and macOS, and
#'   will not commit `.Renviron` to Git.
#' * An environment variable covers everything that talks to the server's API
#'   (`git.ci.*`, `git.mr*`, `git.project()`). For `git.push()` and `git.pull()`
#'   over HTTPS, Git itself needs the token in its own credential store, so
#'   `git.auth()` treats that as required and offers to copy the token there
#'   (or choose `"both"`). SSH remotes do not need it.
#' * The variable is named for the server: `GITHUB_PAT` for github.com,
#'   `GITLAB_PAT` for gitlab.com, and `GITLAB_PAT_<HOST>` for any other GitLab
#'   (for example `GITLAB_PAT_GIT_MYCOMPANY_COM`), so tokens for different
#'   servers never mix.
#' * If the folder you are working in has its own `.Renviron`, R reads that
#'   instead of the one in your home folder. easygit warns you.
#'
#' For SSH, `git.auth(method = "ssh")` finds your public key and tells you
#' where to paste it.
#'
#' Non-interactive use (CI, scheduled jobs): set one of the environment
#' variables above instead of calling `git.auth()`, and use `git.auth_check()`
#' to confirm it works.
#'
#' @param host Server name, such as `"github.com"`, `"gitlab.com"` or
#'   `"git.mycompany.com"`. Leave it out and easygit uses the server of the
#'   current project's remote; if the project has none (or you want a
#'   different server) it shows a list of the servers it knows about,
#'   including GitHub and GitLab, and lets you choose or type another.
#' @param method `"https"` (token, the default and easiest) or `"ssh"`.
#' @param check If `TRUE`, ask the provider whether the credential works and
#'   what it is allowed to do. This makes one or two small web requests per host.
#' @param keep Where to keep a new token: `"git"` (Git's credential store),
#'   `"renviron"` (your `~/.Renviron` file), `"both"`, or `"ask"` (the default),
#'   which lets easygit pick: Git's store when there is one, both places when the
#'   token is already in `.Renviron`, and a question only when there is no
#'   store. See the section on `.Renviron` below.
#' @param confirm Set to `FALSE` to skip the confirmation question.
#'
#' @return `git.auth_check()` returns the checklist as a tibble with columns
#'   `id`, `check`, `ok` (`TRUE`, `FALSE`, or `NA` when it could not be tested),
#'   `required`, `detail` and `fix`. `git.auth_status()` returns a tibble with one row per host:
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
#' git.auth_check()                # what is set up? changes nothing
#' git.auth()                       # check, then fix what is missing
#' git.auth("gitlab.com")
#' git.auth("git.mycompany.com")    # self-hosted
#' git.auth_remove("github.com")
#' }
git.auth <- function(
  host = NULL,
  method = c("https", "ssh"),
  check = TRUE,
  keep = c("ask", "git", "renviron", "both")
) {
  method <- rlang::arg_match(method)
  keep <- rlang::arg_match(keep)

  if (!is_interactive()) {
    cli::cli_abort(c(
      "Signing in needs a person at the keyboard.",
      "i" = "In scripts, CI or scheduled jobs, set the token as an environment variable instead: {.envvar GITHUB_PAT} for github.com, {.envvar GITLAB_PAT} for gitlab.com, or {.envvar GITLAB_PAT_<HOST>} for another server (for example {.envvar GITLAB_PAT_GIT_MYCOMPANY_COM}).",
      "i" = "To see what is set up without changing anything, run {.code git.auth_check()}."
    ))
  }
  host <- if (is.null(host)) pick_auth_host() else clean_host(host)
  provider <- resolve_or_ask(host, probe = isTRUE(check))

  if (method == "ssh") {
    cli::cli_h1("SSH key for {host}")
    guide_ssh(host, provider)
    return(invisible(host))
  }

  cli::cli_h1("Checking your setup for {host}")
  report <- auth_check(host, provider, check = check)
  print(report)

  broken <- function(r) r$id[r$required & r$ok %in% FALSE]
  todo <- broken(report)
  if (length(todo) == 0) {
    cli::cli_alert_success("You are all set. Nothing to do.")
    cli::cli_text(
      "Try {.code git.push()}, {.code git.ci.status()} or {.code git.mr()}. To start over with a new token, run {.code git.auth_remove(\"{host}\")} first."
    )
    return(invisible(host))
  }

  cli::cli_h2("Fixing what is missing")
  if ("git" %in% todo) {
    cli::cli_abort(c(
      "easygit needs the {.code git} program to store credentials, and it was not found.",
      "i" = "Install it from {.url https://git-scm.com/downloads/}, restart R, and run {.code git.auth(\"{host}\")} again."
    ))
  }
  if ("identity" %in% todo) {
    setup_identity()
  }
  # Credential storage is only needed if the token is going into it. When the
  # choice is still open ("ask"), or it is .Renviron, wait: setting up storage
  # that nobody will use would be one more thing to get through.
  if ("storage" %in% todo && keep %in% c("git", "both")) {
    ensure_credential_helper()
  }
  if (any(c("token", "valid", "scopes") %in% todo)) {
    get_token(host, provider, report, check = check, keep = keep)
  } else if ("gitstore" %in% todo) {
    copy_token_to_git_store(host, provider, check = check)
  }

  cli::cli_h2("Checking again")
  after <- auth_check(host, provider, check = check)
  print(after)
  if (length(broken(after)) == 0) {
    cli::cli_alert_success("All set.")
  } else {
    cli::cli_alert_warning(
      "Something is still missing. Follow the arrows above, then run {.code git.auth(\"{host}\")} again."
    )
  }
  invisible(host)
}

#' @rdname git.auth
#' @export
git.auth_check <- function(host = NULL, check = TRUE) {
  if (is.null(host)) {
    from_repo <- repo_hosts()
    if (length(from_repo) == 1) {
      host <- from_repo
    } else {
      host <- "github.com"
      cli::cli_alert_info(
        "This project has no single remote, so checking {.field github.com}. Pass {.arg host} to check another server."
      )
    }
  }
  host <- clean_host(host)
  auth_check(host, resolve_provider(host, probe = isTRUE(check)), check = check)
}

# What would it take for this person to use this server? One row per
# requirement, saying whether it is met and, if not, how to fix it.
auth_check <- function(host, provider, check = TRUE) {
  tok <- auth_token(host)
  unknown <- list(ok = NA, user = NA_character_, scopes = NA_character_)
  who <- if (!is.null(tok) && isTRUE(check)) {
    api_user(host, provider, tok$token)
  } else {
    unknown
  }
  sc <- scope_status(provider, who$scopes %||% NA_character_)
  from_env <- !is.null(tok) && grepl("^environment variable", tok$source)
  helper <- current_credential_helper()
  # Push, pull and clone read the token from Git's credential store. API commands
  # also accept an environment variable, so a token can work for one and not the
  # other.
  in_git_store <- if (is.null(tok)) {
    NA
  } else if (!from_env) {
    TRUE
  } else if (length(helper)) {
    !is.null(stored_credential(host))
  } else {
    FALSE
  }
  keys <- ssh_public_keys()
  login <- auth_cmd(host)

  row <- function(id, label, ok, required, detail, fix = NA_character_) {
    tibble::tibble(
      id = id,
      check = label,
      ok = ok,
      required = required,
      detail = detail,
      fix = fix
    )
  }
  out <- rbind(
    row(
      "git",
      "Git program",
      git_available(),
      TRUE,
      if (git_available()) "found" else "not found",
      "Install Git from https://git-scm.com/downloads/"
    ),
    row(
      "identity",
      "Your name and email",
      identity_configured(),
      TRUE,
      if (identity_configured()) {
        "set"
      } else {
        "not set (commits are signed with them)"
      },
      "git.auth() will ask for them, or run git.identity(\"Your Name\", \"you@example.com\")"
    ),
    row(
      "storage",
      "Credential storage",
      length(helper) > 0,
      TRUE,
      if (length(helper)) {
        helper[1]
      } else {
        "none: push, pull and clone have nowhere to find a token"
      },
      "git.auth() will offer to set one up"
    ),
    row(
      "token",
      paste("A token for", host),
      !is.null(tok),
      TRUE,
      if (is.null(tok)) "none found" else tok$source,
      paste0("Create one: ", login)
    ),
    row(
      "valid",
      paste(host, "accepts it"),
      if (is.null(tok)) NA else who$ok,
      TRUE,
      if (is.null(tok)) {
        "no token to test"
      } else if (!isTRUE(check)) {
        "not checked"
      } else if (isTRUE(who$ok)) {
        paste("signed in as", who$user)
      } else if (isFALSE(who$ok)) {
        "rejected (expired or revoked)"
      } else {
        "could not reach the server (offline or VPN?)"
      },
      paste0("Make a new token: ", login)
    ),
    row(
      "scopes",
      "Token permissions",
      if (is.null(tok)) NA else sc$ok,
      TRUE,
      if (is.null(tok)) "no token to test" else sc$detail,
      paste0("Make a token with: ", token_scopes(provider))
    ),
    row(
      "gitstore",
      "Token for push and pull",
      in_git_store,
      !is.null(tok),
      if (is.null(tok)) {
        "no token to store"
      } else if (isTRUE(in_git_store)) {
        "in Git's credential store"
      } else {
        "not in Git's credential store, so push, pull and clone will not find it (SSH remotes do not need it)"
      },
      paste0("git.auth(\"", host, "\") will copy it there")
    ),
    row(
      "ssh",
      "SSH key (optional)",
      if (length(keys)) TRUE else NA,
      FALSE,
      if (length(keys)) {
        basename(keys[1])
      } else {
        "none (only needed for git@ addresses)"
      },
      "git.auth(method = \"ssh\")"
    )
  )
  structure(
    out,
    class = c("easygit_auth_report", class(out)),
    host = host,
    provider = provider
  )
}

auth_cmd <- function(host) paste0("git.auth(\"", host, "\")")

#' @export
print.easygit_auth_report <- function(x, ...) {
  for (i in seq_len(nrow(x))) {
    sym <- if (isTRUE(x$ok[i])) {
      cli::col_green(cli::symbol$tick)
    } else if (isFALSE(x$ok[i])) {
      if (x$required[i]) {
        cli::col_red(cli::symbol$cross)
      } else {
        cli::col_yellow(cli::symbol$warning)
      }
    } else if (x$required[i]) {
      cli::col_silver(cli::symbol$line)
    } else {
      cli::col_silver(cli::symbol$bullet)
    }
    cli::cat_line(
      sym,
      " ",
      format(x$check[i], width = 28),
      cli::col_silver(x$detail[i])
    )
    if (isFALSE(x$ok[i]) && !is.na(x$fix[i])) {
      cli::cat_line("    ", cli::symbol$arrow_right, " ", x$fix[i])
    }
  }
  invisible(x)
}

# Do the token's permissions cover what easygit does? GitHub classic tokens and
# GitLab personal access tokens report their scopes; other kinds cannot be read.
scope_status <- function(provider, scopes) {
  required <- switch(provider, github = "repo", gitlab = "api", character())
  extra <- switch(
    provider,
    github = c(workflow = "to start workflows"),
    gitlab = c(write_repository = "to push over HTTPS"),
    character()
  )
  if (length(required) == 0) {
    return(list(ok = NA, detail = "not checked for this kind of server"))
  }
  if (length(scopes) == 1 && is.na(scopes)) {
    return(list(
      ok = NA,
      detail = "cannot be read (fine-grained or non-standard token), so not verified"
    ))
  }
  missing <- setdiff(required, scopes)
  if (length(missing)) {
    return(list(
      ok = FALSE,
      detail = paste0(
        "missing: ",
        paste(missing, collapse = ", "),
        if (length(scopes)) {
          paste0(" (has: ", paste(scopes, collapse = ", "), ")")
        }
      )
    ))
  }
  also <- setdiff(names(extra), scopes)
  note <- if (length(also)) {
    paste0(
      "; add ",
      paste0(also, " ", extra[also], collapse = ", "),
      " if you need that"
    )
  }
  list(ok = TRUE, detail = paste0("has ", paste(scopes, collapse = ", "), note))
}

identity_configured <- function() {
  root <- tryCatch(gert::git_find("."), error = function(e) NULL)
  if (!is.null(root)) {
    return(isTRUE(gert::user_is_configured(repo = root)))
  }
  cfg <- tryCatch(gert::git_config_global(), error = function(e) NULL)
  !is.null(cfg) && all(c("user.name", "user.email") %in% cfg$name)
}

setup_identity <- function() {
  cli::cli_text(
    "Git signs every commit with a name and email. GitHub and GitLab use the email to link your commits to your account. Set them once per computer."
  )
  name <- trimws(read_answer("Your name: "))
  email <- trimws(read_answer(
    "Your email (use the one on your GitHub/GitLab account): "
  ))
  if (!nzchar(name) || !grepl("@", email, fixed = TRUE)) {
    cli::cli_abort(
      "A name and an email address are both needed. Run {.code git.auth()} again to retry."
    )
  }
  git.identity(name, email)
}

# Get a working token saved somewhere easygit can find it, reusing what exists.
get_token <- function(host, provider, report, check = TRUE, keep = "ask") {
  state <- report$ok[report$id == "token"]
  if (isFALSE(state)) {
    cli::cli_alert_info("There is no token for {host} yet.")
  } else if (isFALSE(report$ok[report$id == "valid"])) {
    cli::cli_alert_warning(
      "{host} rejected the saved token. It has probably expired or been revoked."
    )
    drop_stale_credential(host)
  } else {
    cli::cli_alert_warning(
      "The saved token works but lacks permissions easygit needs: {report$detail[report$id == 'scopes']}."
    )
    drop_stale_credential(host)
  }

  if (identical(keep, "ask")) {
    keep <- default_keep(report)
  }
  keep <- choose_keep(keep)

  # 1. Reuse a sign-in the GitHub CLI already has, instead of making a new token
  if (provider == "github" && isTRUE(check)) {
    gh <- gh_cli_token(host)
    if (!is.null(gh)) {
      who <- api_user(host, provider, gh)
      if (isTRUE(who$ok) && isTRUE(scope_status(provider, who$scopes)$ok)) {
        cli::cli_alert_info(
          "The GitHub CLI ({.code gh}) is already signed in to {host} as {.strong {who$user}}."
        )
        if (
          ask_yes_no(
            "Copy that sign-in to where you chose, so easygit can use it?"
          )
        ) {
          save_token(host, provider, gh, who$user, keep)
          return(invisible(TRUE))
        }
      }
    }
  }

  # 2. Otherwise make a new token, step by step
  token_walkthrough(host, provider, check = check, keep = keep)
}

# Pick where a new token goes without making a beginner choose. Git's credential
# store serves both push/pull and the API commands, so it is the default whenever
# a store exists. A token that already lives in .Renviron is kept there too, so
# the old (possibly stale) value is replaced and the two never disagree. With no
# store at all (many Linux servers) the question is a real one, so ask it.
default_keep <- function(report) {
  from_env <- grepl(
    "^environment variable",
    report$detail[report$id == "token"]
  )
  if (from_env) {
    cli::cli_alert_info(
      "Your token is kept in {.file .Renviron}. easygit will save the new one there and in Git's credential store, so every command finds it."
    )
    "both"
  } else if (length(current_credential_helper())) {
    cli::cli_alert_info(
      "easygit will keep the token in Git's credential store. Every command uses it: {.code git.push()}, {.code git.ci.status()}, {.code git.mr()} and the rest."
    )
    "git"
  } else {
    "ask"
  }
}

# The token works through an environment variable, but Git's own store is empty,
# so push, pull and clone would find nothing. Copy it over, with permission.
copy_token_to_git_store <- function(host, provider, check = TRUE) {
  tok <- auth_token(host)
  cli::cli_text(
    "Your token for {host} is saved as an environment variable, which easygit's CI, merge-request and project commands read. {.code git.push()}, {.code git.pull()} and {.code git.clone()} look in Git's credential store instead, and it has no token for {host}."
  )
  if (!ask_yes_no("Copy the token into Git's credential store as well?")) {
    cli::cli_alert_info(
      "Left as it is. Push, pull and clone will fail until the token is in Git's store (or you use SSH)."
    )
    return(invisible(FALSE))
  }
  user <- if (isTRUE(check)) {
    api_user(host, provider, tok$token)$user
  } else {
    NA_character_
  }
  save_token(host, provider, tok$token, user, "git")
}

# Where should the token live? Ask unless the caller already said.
choose_keep <- function(keep) {
  if (!identical(keep, "ask")) {
    return(keep)
  }
  n <- choose_option(
    "Where should easygit keep the token?",
    c(
      "Git's credential store (recommended). Used by git.push() and every other Git tool; your operating system protects it.",
      "Your ~/.Renviron file. Plain text, and permanent until you change or delete the line. Works for CI and merge-request commands everywhere, including servers with no credential store.",
      "Both."
    )
  )
  c("git", "renviron", "both")[n]
}

# Put a token we already hold (not one being pasted) where the person chose.
save_token <- function(host, provider, token, user, keep) {
  if (keep %in% c("git", "both")) {
    ensure_credential_helper()
    who <- if (is.null(user) || is.na(user)) "oauth2" else user
    tryCatch(
      store_token(host, who, token),
      error = function(e) {
        cli::cli_abort(c(
          "Could not store the credential.",
          "x" = "{conditionMessage(e)}"
        ))
      }
    )
    cli::cli_alert_success("Saved in Git's credential store.")
  }
  if (keep %in% c("renviron", "both")) {
    renviron_save(
      token_env_var_name(host, provider),
      token,
      host,
      also_git_store = identical(keep, "both")
    )
  }
  invisible(TRUE)
}

# A stale or under-powered saved token would make the next prompt ask whether to
# replace it, which is one more thing to be confused by. Remove it, with notice.
drop_stale_credential <- function(host) {
  tok <- auth_token(host)
  if (!is.null(tok) && identical(tok$source, "Git credential manager")) {
    removed <- tryCatch(
      {
        remove_credential(host)
        TRUE
      },
      error = function(e) FALSE
    )
    if (removed) {
      cli::cli_alert_info(
        "Removed the old saved token for {host} so the new one can replace it."
      )
    }
  }
  invisible()
}

# What the person has to do on the website, written for the server in question.
# Each step is list(title, lines, open); `open` marks the step that opens the page.
token_steps <- function(host, provider) {
  help <- token_scope_help(provider)
  # An indented sub-list under the "tick these boxes" line (a " " name = indent)
  scope_lines <- stats::setNames(
    paste0("{.field ", names(help), "} - ", help),
    rep(" ", length(help))
  )

  if (provider == "gitlab") {
    list(
      list(
        title = "Open the token page",
        lines = c(
          "Sign in to {host} if it asks you to.",
          "The page is called {.emph Personal access tokens} (in GitLab: your avatar > {.emph Edit profile} > {.emph Access tokens}).",
          "Make sure it is {.strong your own} account's page, not a project's or a group's.",
          "If you see {.emph Page not found}, use the avatar route above. On older GitLab versions the address is {.url https://{host}/-/profile/personal_access_tokens}."
        ),
        open = TRUE
      ),
      list(
        title = "Fill in the form",
        lines = c(
          "Click {.emph Add new token}.",
          "{.field Token name}: type {.code easygit}.",
          "{.field Expiration date}: pick a date. GitLab needs one. 90 days to a year is usual. When it runs out, {.code git.auth()} will tell you and walk you through a new one.",
          "{.field Select scopes}: tick these boxes and leave the rest alone.",
          scope_lines,
          "Click {.emph Create personal access token}."
        )
      ),
      list(
        title = "Copy the token",
        lines = c(
          "The new token appears in a box at the top of the page. It usually starts with {.code glpat-}.",
          "Click the {.emph copy} button next to it. Do not try to select it by hand: that is how pieces get missed.",
          "GitLab shows it {.strong only once}. If you leave the page first, you will have to make another one.",
          "Keep that page open until the next step is finished."
        )
      ),
      list(
        title = "Paste it into R",
        lines = c(
          "A box will appear in RStudio (or a prompt in the console) asking for a {.emph password or token}.",
          "Paste the token there and press Enter. Nothing may show as you paste. That is normal."
        )
      )
    )
  } else if (provider == "github") {
    list(
      list(
        title = "Open the token page",
        lines = c(
          "Sign in to {host} if it asks you to.",
          "The page is called {.emph New personal access token (classic)} (in GitHub: your avatar > {.emph Settings} > {.emph Developer settings} > {.emph Personal access tokens} > {.emph Tokens (classic)}).",
          "If you open the link easygit gives you, the boxes below are already ticked. Just check them."
        ),
        open = TRUE
      ),
      list(
        title = "Fill in the form",
        lines = c(
          "{.field Note}: type {.code easygit}.",
          "{.field Expiration}: pick a length. 90 days is a good start; avoid {.emph No expiration}.",
          "{.field Select scopes}: these boxes should be ticked:",
          scope_lines,
          "If your work uses a GitHub organization with single sign-on, you will authorize the token for it after creating it (the page tells you how).",
          "Scroll down and click the green {.emph Generate token} button."
        )
      ),
      list(
        title = "Copy the token",
        lines = c(
          "The new token appears in a green box. It starts with {.code ghp_}.",
          "Click the {.emph copy} icon next to it. Do not select it by hand.",
          "GitHub shows it {.strong only once}. If you leave the page first, you will have to make another one.",
          "Keep that page open until the next step is finished."
        )
      ),
      list(
        title = "Paste it into R",
        lines = c(
          "A box will appear in RStudio (or a prompt in the console) asking for a {.emph password or token}.",
          "Paste the token there and press Enter. Nothing may show as you paste. That is normal."
        )
      )
    )
  } else {
    list(
      list(
        title = "Open your account settings",
        lines = c(
          "Sign in to {host} and find the page for creating a {.emph personal access token} (often under your profile or account settings).",
          "easygit does not know this server's layout, so these are the general steps."
        ),
        open = TRUE
      ),
      list(
        title = "Create the token",
        lines = c(
          "Name it {.code easygit} and choose an expiry date.",
          "Give it permission to read and write repositories."
        )
      ),
      list(
        title = "Copy the token",
        lines = c(
          "Use the {.emph copy} button. Most servers show the token only once."
        )
      ),
      list(
        title = "Paste it into R",
        lines = c(
          "A box will appear in RStudio (or a prompt in the console). Paste the token and press Enter."
        )
      )
    )
  }
}

token_scope_help <- function(provider) {
  switch(
    provider,
    github = c(
      repo = "read and write your repositories (needed to push, and for pull requests)",
      workflow = "start and manage Actions workflows (optional, but needed for git.ci.run())",
      `read:org` = "see which organizations you belong to (optional)"
    ),
    gitlab = c(
      api = "use GitLab's API: pipelines, merge requests, project info (required)",
      read_repository = "download code over HTTPS",
      write_repository = "push code over HTTPS"
    ),
    c(repository = "read and write access to repositories")
  )
}

token_walkthrough <- function(host, provider, check = TRUE, keep = "git") {
  if (!host_reachable(host)) {
    cli::cli_alert_warning(
      "easygit could not reach {.field {host}} from this computer."
    )
    cli::cli_bullets(c(
      "i" = "Internal servers usually need the company {.strong VPN} (or being on the office network). Connect, then continue.",
      "i" = "If {host} is spelled wrong, press {.code n}, and run {.code git.auth(\"the-right-name\")}."
    ))
    if (!ask_yes_no("Continue anyway?")) {
      cli::cli_abort("Canceled. Nothing was changed.")
    }
  }

  # Someone who already made a token should not have to sit through how to make one
  if (has_token_already(host)) {
    cli::cli_h2("Paste your token")
    cli::cli_bullets(c(
      "*" = "Have the token ready to copy. It is the long code, such as one starting {.code ghp_} (GitHub) or {.code glpat-} (GitLab).",
      "*" = "A box will appear in RStudio (or a prompt in the console) asking for a {.emph password or token}. Paste the token there and press Enter. Nothing may show as you paste.",
      "!" = "Paste it only into that box. Never into a chat, an email or a script: anyone who sees it can act as you.",
      "i" = "It needs {.field {names(token_scope_help(provider))[1]}} permission at least. easygit checks this afterwards and tells you if something is missing."
    ))
    if (keep %in% c("git", "both")) {
      ensure_credential_helper()
    }
    return(store_and_verify(host, provider, check = check, keep = keep))
  }

  where <- switch(
    keep,
    renviron = "your ~/.Renviron file",
    both = "your computer's credential store and your ~/.Renviron file",
    "your computer's credential store"
  )
  cli::cli_text(
    "easygit signs in with a {.strong personal access token}: a long, password-like code that you create on {host}. It goes into {where}, never into your project or your R history. This takes about two minutes and has four steps."
  )
  steps <- token_steps(host, provider)
  total <- length(steps)
  for (i in seq_len(total)) {
    step <- steps[[i]]
    cli::cli_h2("Step {i} of {total}: {step$title}")
    bullets <- step$lines
    kind <- names(bullets)
    if (is.null(kind)) {
      kind <- rep("", length(bullets))
    }
    kind[!nzchar(kind)] <- "*"
    cli::cli_bullets(stats::setNames(unname(bullets), kind))
    if (isTRUE(step$open)) {
      open_token_page(host, provider)
    }
    if (i < total) {
      pause_step()
    }
  }

  if (keep %in% c("git", "both")) {
    ensure_credential_helper()
  }
  store_and_verify(host, provider, check = check, keep = keep)
}

has_token_already <- function(host) {
  ask_yes_no(paste0(
    "Do you already have a personal access token for ",
    host,
    " that you can copy?"
  ))
}

pause_step <- function() {
  ans <- tolower(trimws(read_answer(
    "Press Enter when you are ready for the next step (or type q to stop): "
  )))
  if (ans %in% c("q", "quit")) {
    cli::cli_abort(
      "Canceled. Nothing was changed. Run {.code git.auth()} again whenever you like."
    )
  }
  invisible(ans)
}

# Does anything answer at this address? Any HTTP reply, even an error, counts.
host_reachable <- function(host) {
  req <- httr2::request(paste0("https://", host))
  req <- httr2::req_error(
    httr2::req_timeout(req, 6),
    is_error = function(resp) FALSE
  )
  !is.null(tryCatch(httr2::req_perform(req), error = function(e) NULL))
}

# Take the pasted token, test it, save it where the person chose, and help them
# recover from the usual slips.
store_and_verify <- function(
  host,
  provider,
  check = TRUE,
  keep = "git",
  max_tries = 3L
) {
  for (attempt in seq_len(max_tries)) {
    outcome <- if (identical(keep, "git")) {
      paste_into_credential_store(host, provider, check)
    } else {
      paste_and_save(host, provider, check, keep)
    }
    if (is.null(outcome$problem)) {
      return(invisible(TRUE))
    }

    cli::cli_alert_danger("That did not work: {outcome$problem}.")
    explain_token_failure(host, provider)
    if (isTRUE(outcome$saved)) {
      tryCatch(remove_credential(host), error = function(e) NULL)
    }
    if (attempt == max_tries || !ask_yes_no("Try pasting the token again?")) {
      cli::cli_alert_warning(
        "Stopping here. When you are ready, run {.code git.auth(\"{host}\")} again. A new token is quick to make."
      )
      return(invisible(FALSE))
    }
  }
  invisible(FALSE)
}

# The credential store asks for the token itself (gitcreds' own prompt), so the
# token is read back from the store to be checked.
paste_into_credential_store <- function(host, provider, check) {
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
  tok <- auth_token(host)
  if (is.null(tok)) {
    cli::cli_alert_warning(
      "Nothing was saved. The box may have been closed or left empty."
    )
    return(list(problem = "nothing was pasted", saved = FALSE))
  }
  problem <- token_format_problem(tok$token, provider)
  if (is.null(problem) && isTRUE(check)) {
    who <- api_user(host, provider, tok$token)
    if (isFALSE(who$ok)) {
      problem <- "the server did not accept it"
    } else if (isTRUE(who$ok)) {
      cli::cli_alert_success(
        "{host} accepted it: signed in as {.strong {who$user}}."
      )
    }
  }
  list(problem = problem, saved = TRUE)
}

# For .Renviron the token is read here, from a hidden prompt, and only saved once
# it has been checked, so a bad paste never reaches the file.
paste_and_save <- function(host, provider, check, keep) {
  token <- read_secret(paste0(
    "Paste your ",
    host,
    " token, then press Enter: "
  ))
  if (!nzchar(token)) {
    cli::cli_alert_warning(
      "Nothing was pasted. The box may have been closed or left empty."
    )
    return(list(problem = "nothing was pasted", saved = FALSE))
  }
  problem <- token_format_problem(token, provider)
  if (!is.null(problem)) {
    return(list(problem = problem, saved = FALSE))
  }
  who <- list(ok = NA, user = NA_character_)
  if (isTRUE(check)) {
    who <- api_user(host, provider, token)
    if (isFALSE(who$ok)) {
      return(list(problem = "the server did not accept it", saved = FALSE))
    }
    if (isTRUE(who$ok)) {
      cli::cli_alert_success(
        "{host} accepted it: signed in as {.strong {who$user}}."
      )
    }
  }
  save_token(host, provider, token, who$user, keep)
  list(problem = NULL, saved = TRUE)
}

token_format_problem <- function(token, provider) {
  if (grepl("[[:space:]]", token)) {
    return("the token contains a space or line break (a copy-and-paste slip)")
  }
  if (grepl("://", token, fixed = TRUE) || grepl("^www[.]", token)) {
    return("what was pasted looks like a web address, not a token")
  }
  if (nchar(token) < 20) {
    return("it is too short to be a token, so some of it was probably missed")
  }
  NULL
}

explain_token_failure <- function(host, provider) {
  tips <- c(
    "*" = "Copy the token again with the {.emph copy} button instead of selecting it by hand. Pieces at the start or end get missed.",
    "*" = "It must be a {.strong personal} access token created on {.field {host}}, not a token from another server, or a project or group token.",
    "*" = "Check it has not expired and was not deleted. If the page showing it is closed, make a new one.",
    "*" = "The scopes ticked on the form must include {.field {names(token_scope_help(provider))[1]}}."
  )
  if (provider == "github") {
    tips <- c(
      tips,
      "*" = "If your organization uses single sign-on, open the token's page on GitHub and click {.emph Configure SSO}, then {.emph Authorize}."
    )
  }
  tips <- c(tips, "*" = "Internal server? Make sure the VPN is connected.")
  cli::cli_alert_info("Most common causes, in order:")
  cli::cli_bullets(tips)
}

# Open the right "create a token" page. For github.com, usethis already knows
# the page and sensible scopes, so use it when it is installed.
open_token_page <- function(host, provider) {
  url <- token_page(host, provider)
  if (
    provider == "github" &&
      host == "github.com" &&
      getOption("easygit.use_usethis", TRUE) &&
      requireNamespace("usethis", quietly = TRUE)
  ) {
    if (ask_yes_no("Open GitHub's token page in your browser for you?")) {
      usethis::create_github_token(
        scopes = c("repo", "workflow", "read:org"),
        description = "easygit"
      )
    } else {
      cli::cli_alert_info("Open this yourself: {.url {url}}")
    }
    return(invisible())
  }
  if (is.na(url)) {
    cli::cli_alert_info(
      "Open {.url https://{host}} in your browser and find the token page, as described above."
    )
  } else if (ask_yes_no("Open the token page in your browser for you?")) {
    browse_url(url)
    cli::cli_alert_info(
      "If nothing opened (common on remote servers such as Workbench), copy this address into your browser: {.url {url}}"
    )
  } else {
    cli::cli_alert_info("Open this address in your browser: {.url {url}}")
  }
  invisible()
}

# The token the GitHub CLI holds for this host, if any. Never printed.
gh_cli_token <- function(host) {
  gh <- unname(Sys.which("gh"))
  if (!nzchar(gh)) {
    return(NULL)
  }
  res <- tryCatch(
    processx::run(
      gh,
      c("auth", "token", "--hostname", host),
      error_on_status = FALSE,
      timeout = 10
    ),
    error = function(e) NULL
  )
  if (is.null(res) || res$status != 0) {
    return(NULL)
  }
  tok <- trimws(res$stdout)
  if (nzchar(tok)) tok else NULL
}

store_token <- function(host, user, token) {
  withr::with_envvar(
    c(GCM_INTERACTIVE = "never"),
    gitcreds::gitcreds_approve(list(
      protocol = "https",
      host = host,
      username = user,
      password = token
    ))
  )
  invisible(TRUE)
}

#' @rdname git.auth
#' @export
git.auth_status <- function(host = NULL, check = TRUE) {
  hosts <- if (is.null(host)) {
    unique(c(
      "github.com",
      "gitlab.com",
      repo_hosts(),
      names(getOption("easygit.providers", character())),
      getOption("easygit.hosts")
    ))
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
  structure(
    out,
    class = c("easygit_auth", class(out)),
    helper = current_credential_helper()
  )
}

#' @export
print.easygit_auth <- function(x, ...) {
  for (i in seq_len(nrow(x))) {
    host <- x$host[i]
    if (!x$credential[i]) {
      cli::cat_line(cli::format_inline(
        "{cli::col_silver(cli::symbol$line)} {.strong {host}}: no credential. Run {.code git.auth(\"{host}\")}."
      ))
    } else if (isTRUE(x$valid[i])) {
      cli::cat_line(cli::format_inline(
        "{cli::col_green(cli::symbol$tick)} {.strong {host}}: signed in as {.strong {x$user[i]}} ({x$source[i]})"
      ))
    } else if (isFALSE(x$valid[i])) {
      cli::cat_line(cli::format_inline(
        "{cli::col_red(cli::symbol$cross)} {.strong {host}}: credential found ({x$source[i]}) but the server rejected it. Run {.code git.auth(\"{host}\")}."
      ))
    } else {
      cli::cat_line(cli::format_inline(
        "{cli::col_yellow(cli::symbol$warning)} {.strong {host}}: credential found ({x$source[i]}), not verified."
      ))
    }
  }
  helper <- attr(x, "helper")
  if (length(helper) == 0) {
    cli::cat_line(cli::format_inline(
      "{cli::col_yellow(cli::symbol$warning)} No credential storage is configured on this computer, so a token cannot be saved. {.code git.auth()} will set one up."
    ))
  } else {
    cli::cat_line(cli::format_inline(
      "{cli::symbol$info} Credential storage: {.field {helper[1]}}"
    ))
  }
  if (any(x$ssh_key)) {
    cli::cat_line(cli::format_inline(
      "{cli::symbol$info} An SSH key exists on this computer (used for {.field git@} addresses)."
    ))
  }
  invisible(x)
}

#' @rdname git.auth
#' @export
git.auth_remove <- function(host = NULL, confirm = TRUE) {
  host <- if (is.null(host)) {
    pick_auth_host(only_signed_in = TRUE)
  } else {
    clean_host(host)
  }
  tok <- auth_token(host)
  if (is.null(tok)) {
    cli::cli_alert_info("No credential found for {host}. Nothing to remove.")
    return(invisible(host))
  }
  if (grepl("^environment variable", tok$source)) {
    var <- sub("^environment variable ", "", tok$source)
    if (!renviron_has(var)) {
      cli::cli_abort(c(
        "The credential for {host} comes from the {tok$source}, which is not set in {.file {renviron_path()}}.",
        "i" = "easygit can only remove a line it can see in that file. Remove the variable wherever you set it."
      ))
    }
    confirm_action(
      what = paste0(
        "delete the ",
        var,
        " line from ",
        renviron_path(),
        ". That signs easygit out of ",
        host,
        " in every future R session"
      ),
      confirm = confirm
    )
    renviron_unset(var)
    Sys.unsetenv(var)
    cli::cli_alert_success(
      "Removed {.field {var}} from {.file {renviron_path()}}. It remains valid on the website until you delete the token there."
    )
    if (!is.null(auth_token(host))) {
      cli::cli_alert_info(
        "A token is also saved in Git's credential store. Run {.code git.auth_remove(\"{host}\")} again to remove that one too."
      )
    }
    return(invisible(host))
  }
  confirm_action(
    what = paste0(
      "remove the saved sign-in for ",
      host,
      " from your computer's credential manager (this affects every Git tool, not just R)"
    ),
    confirm = confirm
  )
  tryCatch(
    remove_credential(host),
    error = function(e) {
      cli::cli_abort(c(
        "Could not remove the credential.",
        "x" = "{conditionMessage(e)}"
      ))
    }
  )
  cli::cli_alert_success(
    "Removed the saved credential for {host}. It remains valid on the website until you delete the token there."
  )
  invisible(host)
}

# Internals --------------------------------------------------------------------

# Which server do you mean? Use the project's own remote when it is
# unambiguous; otherwise offer the servers easygit knows about.
pick_auth_host <- function(only_signed_in = FALSE, call = rlang::caller_env()) {
  from_repo <- repo_hosts()
  if (length(from_repo) == 1 && !only_signed_in) {
    cli::cli_alert_info(
      "Using {.field {from_repo}}, the server of this project's remote."
    )
    return(from_repo)
  }
  known <- unique(c(
    from_repo,
    "github.com",
    "gitlab.com",
    names(getOption("easygit.providers", character())),
    getOption("easygit.hosts")
  ))
  if (only_signed_in) {
    known <- known[vapply(
      known,
      function(h) !is.null(auth_token(h)),
      logical(1)
    )]
    if (length(known) == 0) {
      cli::cli_abort(
        "You are not signed in to any server easygit knows about.",
        call = call
      )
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
  other <- clean_host(read_answer(
    "Server name (for example git.mycompany.com): "
  ))
  if (!nzchar(other)) {
    cli::cli_abort("Canceled. Nothing was changed.", call = call)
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
  if (is.na(url) || !nzchar(url)) {
    return(NA_character_)
  }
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
  if (is.null(root)) {
    return(character())
  }
  remotes <- tryCatch(gert::git_remote_list(repo = root), error = function(e) {
    NULL
  })
  if (is.null(remotes) || nrow(remotes) == 0) {
    return(character())
  }
  hosts <- vapply(remotes$url, host_from_url, character(1), USE.NAMES = FALSE)
  unique(hosts[!is.na(hosts) & grepl("[.]", hosts)])
}

token_env_vars <- function(provider) {
  switch(
    provider,
    github = c("GITHUB_PAT", "GITHUB_TOKEN", "GH_TOKEN"),
    gitlab = c("GITLAB_PAT", "GITLAB_TOKEN"),
    c("GIT_TOKEN")
  )
}

token_page <- function(host, provider) {
  switch(
    provider,
    github = paste0(
      "https://",
      host,
      "/settings/tokens/new?scopes=repo,workflow,read:org&description=easygit"
    ),
    gitlab = paste0(
      "https://",
      host,
      "/-/user_settings/personal_access_tokens?name=easygit&scopes=api,read_repository,write_repository"
    ),
    NA_character_
  )
}

token_scopes <- function(provider) {
  switch(
    provider,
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
#
# Environment variables, in order:
#   1. the one easygit writes for this host (GITLAB_PAT_GIT_MYCOMPANY_COM)
#   2. the usual names, but ONLY for the server they belong to: GITHUB_PAT,
#      GITHUB_TOKEN and GH_TOKEN for github.com; GITLAB_PAT and GITLAB_TOKEN for
#      gitlab.com. A token for one server must never be sent to another.
auth_token <- function(host) {
  for (v in host_env_vars(host)) {
    val <- Sys.getenv(v, "")
    if (nzchar(val)) {
      return(list(token = val, source = paste0("environment variable ", v)))
    }
  }
  generic <- if (host %in% c("github.com", "www.github.com")) {
    token_env_vars("github")
  } else if (host == "gitlab.com") {
    token_env_vars("gitlab")
  } else {
    character()
  }
  for (v in generic) {
    val <- Sys.getenv(v, "")
    if (nzchar(val)) {
      return(list(token = val, source = paste0("environment variable ", v)))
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
    git_cli(
      c("config", "--get-all", "credential.helper"),
      getwd(),
      ok_fail = TRUE
    ),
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
ensure_credential_helper <- function(
  windows = .Platform$OS.type == "windows",
  call = rlang::caller_env()
) {
  helper <- current_credential_helper()
  if (length(helper)) {
    return(invisible(helper))
  }
  cli::cli_alert_warning(
    "This computer has no place set up to keep sign-in tokens."
  )
  if (windows) {
    cli::cli_abort(
      c(
        "Git for Windows normally includes the Git Credential Manager, but it is not configured here.",
        "i" = "Reinstall Git from {.url https://git-scm.com/downloads/} (keep the Credential Manager option ticked), restart R, and run {.code git.auth()} again."
      ),
      call = call
    )
  }
  cli::cli_text(
    "This is normal on Linux servers, including Posit Workbench. Choose where easygit should keep your token:"
  )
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
    cli::cli_alert_success(
      "Tokens will be saved in {.file ~/.git-credentials}. Revoke a token on the website if it is ever exposed."
    )
  } else {
    cli::cli_abort(
      c(
        "No credential storage was set up, so nothing was saved.",
        "i" = "For API features (CI, merge requests), let easygit save the token in your {.file ~/.Renviron}: run {.code git.auth(keep = \"renviron\")}.",
        "i" = "For pushing and pulling, SSH keys also work: {.code git.auth(method = \"ssh\")}."
      ),
      call = call
    )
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
      suppressMessages(gitcreds::gitcreds_get(
        paste0("https://", host),
        use_cache = FALSE,
        set_cache = FALSE
      )),
      error = function(e) NULL
    )
  )
}

api_base <- function(host, provider) {
  if (provider == "github") {
    if (host %in% c("github.com", "www.github.com")) {
      "https://api.github.com"
    } else {
      paste0("https://", host, "/api/v3")
    }
  } else if (provider == "gitlab") {
    paste0("https://", host, "/api/v4")
  } else {
    NA_character_
  }
}

# Ask the provider who this token belongs to. Returns list(ok, user) where ok is
# TRUE (valid), FALSE (rejected) or NA (could not tell).
api_user <- function(host, provider, token) {
  no_answer <- function(ok) {
    list(ok = ok, user = NA_character_, scopes = NA_character_)
  }
  base <- api_base(host, provider)
  if (is.na(base)) {
    return(no_answer(NA))
  }
  req <- httr2::request(paste0(base, "/user"))
  req <- if (provider == "github") {
    httr2::req_headers(
      req,
      Authorization = paste("Bearer", token),
      Accept = "application/vnd.github+json"
    )
  } else {
    httr2::req_headers(req, `PRIVATE-TOKEN` = token)
  }
  req <- httr2::req_error(
    httr2::req_timeout(req, 10),
    is_error = function(resp) FALSE
  )
  resp <- tryCatch(httr2::req_perform(req), error = function(e) NULL)
  if (is.null(resp)) {
    return(no_answer(NA))
  }
  status <- httr2::resp_status(resp)
  if (status == 200) {
    body <- tryCatch(httr2::resp_body_json(resp), error = function(e) list())
    user <- body$login %||% body$username %||% NA_character_
    scopes <- if (provider == "github") {
      github_scopes(resp)
    } else {
      gitlab_scopes(base, token)
    }
    list(ok = TRUE, user = user, scopes = scopes)
  } else if (status %in% c(401, 403)) {
    no_answer(FALSE)
  } else {
    no_answer(NA)
  }
}

# GitHub classic tokens list their scopes in a response header. Fine-grained
# tokens send none, which means "cannot tell" (NA), not "no permissions".
github_scopes <- function(resp) {
  header <- httr2::resp_header(resp, "x-oauth-scopes")
  if (is.null(header)) {
    return(NA_character_)
  }
  scopes <- trimws(strsplit(header, ",", fixed = TRUE)[[1]])
  scopes[nzchar(scopes)]
}

# GitLab reports a personal access token's scopes at a separate endpoint
# (GitLab 15.5 and later). Older servers, and OAuth tokens, give NA.
gitlab_scopes <- function(base, token) {
  req <- httr2::request(paste0(base, "/personal_access_tokens/self"))
  req <- httr2::req_headers(req, `PRIVATE-TOKEN` = token)
  req <- httr2::req_error(
    httr2::req_timeout(req, 10),
    is_error = function(resp) FALSE
  )
  resp <- tryCatch(httr2::req_perform(req), error = function(e) NULL)
  if (is.null(resp) || httr2::resp_status(resp) != 200) {
    return(NA_character_)
  }
  body <- tryCatch(httr2::resp_body_json(resp), error = function(e) NULL)
  if (is.null(body) || is.null(body$scopes)) {
    NA_character_
  } else {
    as.character(unlist(body$scopes))
  }
}

ssh_dir <- function() file.path(path.expand("~"), ".ssh")

ssh_public_keys <- function() {
  dir <- ssh_dir()
  if (!dir.exists(dir)) {
    return(character())
  }
  list.files(dir, pattern = "^id_.*[.]pub$", full.names = TRUE)
}

guide_ssh <- function(host, provider) {
  keys <- ssh_public_keys()
  page <- switch(
    provider,
    github = paste0("https://", host, "/settings/ssh/new"),
    gitlab = paste0("https://", host, "/-/user_settings/ssh_keys"),
    NA_character_
  )
  if (length(keys) == 0) {
    cli::cli_alert_warning("No SSH key found in {.path ~/.ssh}.")
    if (
      is_interactive() &&
        ask_yes_no(
          "Create one now and register it with your account on this server?"
        )
    ) {
      made <- git.ssh_key_new(host, confirm = FALSE)
      return(invisible(made))
    }
    cli::cli_bullets(c(
      "i" = "Create one and register it in one step with {.code git.ssh_key_new(\"{host}\")}.",
      "i" = "Then run {.code git.auth(\"{host}\", method = \"ssh\")} again."
    ))
    return(invisible(NULL))
  }
  key <- keys[1]
  cli::cli_alert_success("Found an SSH key: {.file {key}}")
  cli::cli_text(
    "Add this {.emph public} key to your {host} account (it is safe to share; never share the file without {.code .pub}):"
  )
  cli::cat_line()
  cli::cat_line(readLines(key, warn = FALSE))
  cli::cat_line()
  if (
    is_interactive() &&
      ask_yes_no(paste0("Register this key with ", host, " for you now?"))
  ) {
    git.ssh_key_add(host, key = key, confirm = FALSE)
    return(invisible(key))
  }
  if (!is.na(page)) {
    if (ask_yes_no("Open the page where you paste it?")) {
      browse_url(page)
    } else {
      cli::cli_alert_info("Open {.url {page}} and paste the key above.")
    }
  }
  cli::cli_alert_info(
    "Then use SSH addresses such as {.val git@{host}:user/repo.git} for your remotes."
  )
  invisible(key)
}
