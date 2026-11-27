#' SSH keys: create one, register it, test it
#'
#' An **SSH key** is a pair of files that let Git sign in to GitHub or GitLab
#' without a token: a *private* key that stays on your computer and a *public*
#' key you register with the server. These commands do the whole job from R.
#'
#' * `git.ssh_key_new()` creates a new key pair (the modern Ed25519 kind) in
#'   `~/.ssh`, and by default registers its public half with your account.
#'   It never overwrites a key that already exists.
#' * `git.ssh_key_add()` registers a key you already have (just the *public*
#'   half is ever sent) with your account on GitHub or GitLab. It checks first
#'   whether the server already knows it.
#' * `git.ssh_test()` checks that signing in with the key works, and says who
#'   the server thinks you are.
#'
#' After that, use SSH addresses for your remotes, or switch an existing remote
#' over with [git.remote_protocol()].
#'
#' @section The private key:
#' The private key file never leaves your computer and easygit never prints it.
#' By default it has no passphrase, so the file's permissions are what protect
#' it: the same level of protection as a token kept in `.Renviron`. Use
#' `passphrase = TRUE` to protect it with a passphrase you type at a hidden
#' prompt. On a shared computer, the passphrase is briefly visible to other
#' users in the system's process list while the key is made; on shared servers,
#' prefer HTTPS with [git.auth()].
#'
#' @section What it needs:
#' The `ssh-keygen` and `ssh` programs, which come with Git for Windows, macOS
#' and Linux. GitHub needs a token with the `admin:public_key` permission to
#' register keys (or `write:public_key`); GitLab needs `api`. `git.auth()`
#' explains permission problems if the server refuses.
#'
#' @param host Server name, for example `"github.com"` or
#'   `"git.mycompany.com"`. If you are signed in to only one server, that one is
#'   used.
#' @param title The name shown next to the key in your account settings.
#'   Defaults to your computer's name.
#' @param upload Register the new key with your account straight away.
#' @param passphrase Protect the private key with a passphrase (typed at a
#'   hidden prompt). See the section on the private key.
#' @param key Path of the *public* key (ending `.pub`) to register. `NULL` uses
#'   the first one found in `~/.ssh`.
#' @param confirm Set to `FALSE` to skip the confirmation question (scripts).
#'
#' @return `git.ssh_key_new()` and `git.ssh_key_add()` invisibly return the
#'   path of the public key. `git.ssh_test()` returns `TRUE` or `FALSE`
#'   invisibly.
#' @family provider
#' @export
#' @examples
#' \dontrun{
#' git.ssh_key_new("github.com")
#' git.remote_protocol("origin", "ssh")
#' git.ssh_test("github.com")
#' }
git.ssh_key_new <- function(
  host = NULL,
  title = NULL,
  upload = TRUE,
  passphrase = FALSE,
  confirm = TRUE
) {
  existing <- ssh_public_keys()
  if (length(existing)) {
    cli::cli_abort(c(
      "You already have an SSH key: {.file {existing[1]}}.",
      "i" = "easygit never replaces a key. Register this one with {.code git.ssh_key_add()}.",
      "i" = "To make a second, separate key, create it in a terminal with {.code ssh-keygen}."
    ))
  }
  keygen <- find_ssh_tool("ssh-keygen")
  dir <- ssh_dir()
  path <- file.path(dir, "id_ed25519")
  comment <- title %||% default_key_title()
  confirm_action(
    what = paste0(
      "create a new SSH key pair in ",
      dir,
      if (isTRUE(upload)) " and register its public half with your account"
    ),
    details = paste0(
      "The private key stays on this computer",
      if (!isTRUE(passphrase)) {
        " and has no passphrase; the file's permissions protect it"
      }
    ),
    confirm = confirm
  )
  pass <- ""
  if (isTRUE(passphrase)) {
    pass <- read_secret("Choose a passphrase for the key: ")
    again <- read_secret("Type it again: ")
    if (!nzchar(pass) || !identical(pass, again)) {
      cli::cli_abort(
        "The passphrases were empty or did not match. Nothing was created."
      )
    }
  }
  if (!dir.exists(dir)) {
    dir.create(dir, recursive = TRUE, mode = "0700")
  }
  res <- run_tool(
    keygen,
    c("-t", "ed25519", "-C", comment, "-f", path, "-N", pass, "-q")
  )
  if (res$status != 0 || !file.exists(paste0(path, ".pub"))) {
    err <- trimws(res$stderr)
    cli::cli_abort(c(
      "{.code ssh-keygen} could not create the key.",
      "x" = "{err}"
    ))
  }
  cli::cli_alert_success("Created an SSH key: {.file {paste0(path, '.pub')}}")
  pub <- paste0(path, ".pub")
  if (isTRUE(upload)) {
    git.ssh_key_add(host, key = pub, title = comment, confirm = FALSE)
  } else {
    cli::cli_alert_info("Register it later with {.code git.ssh_key_add()}.")
  }
  invisible(pub)
}

#' @rdname git.ssh_key_new
#' @export
git.ssh_key_add <- function(
  host = NULL,
  key = NULL,
  title = NULL,
  confirm = TRUE
) {
  keys <- ssh_public_keys()
  key <- key %||% (if (length(keys)) keys[1] else NULL)
  if (is.null(key) || !file.exists(key)) {
    cli::cli_abort(c(
      "There is no SSH key to register.",
      "i" = "Make one with {.code git.ssh_key_new()}."
    ))
  }
  if (!grepl("[.]pub$", key)) {
    cli::cli_abort(c(
      "{.file {key}} is not a public key: those end in {.code .pub}.",
      "i" = "Never share the file without {.code .pub}."
    ))
  }
  line <- trimws(readLines(key, n = 1L, warn = FALSE))
  if (!grepl("^(ssh-|ecdsa-|sk-)", line)) {
    cli::cli_abort("{.file {key}} does not look like an SSH public key.")
  }
  ctx <- server_context(host)
  title <- title %||% default_key_title()
  material <- key_material(line)

  known <- api_list(ctx, "/user/keys", n = 100L)
  if (
    any(vapply(
      known,
      function(k) {
        identical(key_material(pick(k, "key", .default = "")), material)
      },
      logical(1)
    ))
  ) {
    cli::cli_alert_success(
      "{.field {ctx$host}} already has this key. Nothing to add."
    )
    return(invisible(key))
  }
  confirm_action(
    what = paste0(
      "register the public key ",
      basename(key),
      " with your account on ",
      ctx$host,
      " as \"",
      title,
      "\". Anyone holding the matching private key could then sign in as you"
    ),
    confirm = confirm
  )
  api_call(
    ctx,
    "/user/keys",
    method = "POST",
    body = list(title = title, key = line)
  )
  cli::cli_alert_success(
    "Registered {.file {basename(key)}} with {.field {ctx$host}} as {.val {title}}."
  )
  cli::cli_alert_info(
    "Check it with {.code git.ssh_test(\"{ctx$host}\")}, and switch a remote to SSH with {.code git.remote_protocol(\"origin\", \"ssh\")}."
  )
  invisible(key)
}

#' @rdname git.ssh_key_new
#' @export
git.ssh_test <- function(host = NULL) {
  host <- clean_host(host %||% pick_auth_host(only_signed_in = FALSE))
  ssh <- find_ssh_tool("ssh")
  res <- run_tool(
    ssh,
    c(
      "-T",
      "-o",
      "BatchMode=yes",
      "-o",
      "StrictHostKeyChecking=accept-new",
      "-o",
      "ConnectTimeout=15",
      paste0("git@", host)
    ),
    timeout = 30
  )
  reply <- trimws(paste(res$stdout, res$stderr))
  welcomed <- grepl(
    "successfully authenticated|Welcome to GitLab",
    reply,
    ignore.case = TRUE
  )
  if (welcomed) {
    who <- sub("^.*(Hi |Welcome to GitLab, )@?([^!,. ]+).*$", "\\2", reply)
    cli::cli_alert_success(
      "{.field {host}} accepted your SSH key and knows you as {.field {who}}."
    )
    return(invisible(TRUE))
  }
  hint <- if (grepl("permission denied|publickey", reply, ignore.case = TRUE)) {
    "The server did not accept any of your keys. Register one with {.code git.ssh_key_add()}."
  } else if (
    grepl(
      "could not resolve|timed out|connection refused|no route",
      reply,
      ignore.case = TRUE
    )
  ) {
    "Could not reach the server. Check your connection or VPN."
  } else {
    "See the message above."
  }
  shown <- utils::head(strsplit(reply, "\n", fixed = TRUE)[[1]], 3)
  cli::cli_alert_danger("Signing in to {.field {host}} with SSH did not work.")
  cli::cli_bullets(c(
    stats::setNames(shown, rep("x", length(shown))),
    "i" = hint
  ))
  invisible(FALSE)
}

# The key itself, without the comment that follows it: what the server compares.
key_material <- function(line) {
  parts <- strsplit(trimws(line), "[[:space:]]+")[[1]]
  paste(parts[seq_len(min(2, length(parts)))], collapse = " ")
}

default_key_title <- function() {
  paste0("easygit on ", Sys.info()[["nodename"]])
}

# ssh and ssh-keygen are not always on PATH on Windows, but Git for Windows
# carries them next to git.
find_ssh_tool <- function(name, call = rlang::caller_env()) {
  found <- unname(Sys.which(name))
  if (nzchar(found)) {
    return(found)
  }
  git <- unname(Sys.which("git"))
  if (nzchar(git)) {
    root <- dirname(dirname(git))
    for (rel in c("usr/bin", "../usr/bin", "bin")) {
      candidate <- normalizePath(
        file.path(
          root,
          rel,
          paste0(name, if (.Platform$OS.type == "windows") ".exe")
        ),
        winslash = "/",
        mustWork = FALSE
      )
      if (file.exists(candidate)) {
        return(candidate)
      }
    }
  }
  cli::cli_abort(
    c(
      "easygit needs the {.code {name}} program, which was not found.",
      "i" = "It comes with Git: install it from {.url https://git-scm.com/downloads/}, then restart R."
    ),
    call = call
  )
}

# Run an external program and hand back its status and output (never an error).
run_tool <- function(command, args, timeout = Inf) {
  processx::run(command, args, error_on_status = FALSE, timeout = timeout)
}
