# A copy of libgit2 built into the user's own folder ----------------------------
#
# The gert package does the Git work through libgit2. On Windows and macOS gert
# ships its own copy. On Linux it expects the system's, and a gert built for
# another system (a prebuilt binary, say) fails to load with the full message
#
#   libgit2.so.1.7: cannot open shared object file: No such file or directory
#
# This can happen even though gert looks as if it installed successfully:
# install.packages("gert") of a binary only unpacks files and reports DONE. The
# system library is not looked for until gert.so is loaded, which is the first
# library("gert") or loadNamespace("gert"), so the failure shows up later and
# somewhere else (here, when easygit loads). gert_problem() reports it.
#
# git.setup_libgit2() builds that one library into a folder the user owns, then
# easygit loads it before gert needs it.
#
# Why preload instead of setting LD_LIBRARY_PATH in .Renviron: the system loader
# reads that variable once, when R starts, which is before R reads .Renviron.
# A library that is already loaded is matched by its name, so loading the file
# first is enough for gert's own load to find it.

libgit2_version <- "1.7.2"
# The commit that tag v1.7.2 points to. Anything else is refused.
libgit2_commit <- "a418d9d4ab87bae16b87d8f37143a4687ae0e4b2"
# gert 2.x links against this name, so the build must provide exactly it.
libgit2_soname <- "libgit2.so.1.7"

is_linux <- function() {
  Sys.info()[["sysname"]] == "Linux"
}

# R's own per-user data folder. It lives outside the package library, so it
# survives reinstalling or updating easygit, and writing there when the user
# asks for it is what R's package policies expect.
libgit2_dir <- function() {
  file.path(tools::R_user_dir("easygit", "data"), "libgit2")
}

# Called when easygit loads, before anything uses gert. EASYGIT_LIBGIT2 names a
# library kept somewhere custom; otherwise the default install folder is tried,
# so the usual case needs no setting at all (and a project .Renviron cannot hide
# it). Never stops the load: if the file is bad, gert's own failure is reported
# by .onAttach().
load_libgit2 <- function() {
  path <- Sys.getenv("EASYGIT_LIBGIT2", "")
  if (!nzchar(path)) {
    path <- file.path(libgit2_dir(), "lib", libgit2_soname)
  }
  if (!file.exists(path)) {
    return(FALSE)
  }
  tryCatch(
    {
      dyn.load(path, local = FALSE)
      TRUE
    },
    error = \(e) FALSE
  )
}

# NA if gert loads, otherwise the reason it does not.
gert_problem <- function() {
  tryCatch(
    {
      loadNamespace("gert")
      NA_character_
    },
    error = \(e) conditionMessage(e)
  )
}

# The oldest gert that has everything easygit calls: git_restore(),
# git_revert(), git_config_global_get() and the path argument of git_log() all
# arrived in 2.4.0. Keep this in step with DESCRIPTION.
gert_floor <- "2.4.0"

# NA if gert is new enough, otherwise a sentence saying so.
gert_outdated <- function() {
  have <- utils::packageVersion("gert")
  if (have >= gert_floor) {
    return(NA_character_)
  }
  paste0(
    "Your gert package (",
    have,
    ") is older than the ",
    gert_floor,
    " easygit needs, so some commands will fail. Update it with install.packages(\"gert\")."
  )
}

# Some systems ship pkgconf and not pkg-config; they answer the same question.
pkg_config_has <- function(name) {
  found <- Sys.which(c("pkg-config", "pkgconf"))
  tool <- unname(names(found)[nzchar(found)][1])
  !is.na(tool) &&
    processx::run(tool, c("--exists", name), error_on_status = FALSE)$status ==
      0L
}

# Is a development header installed where compilers look? Covers systems that
# have the library but no pkg-config.
has_header <- function(path, roots = c("/usr/include", "/usr/local/include")) {
  any(file.exists(file.path(roots, path)))
}

openssl_headers <- function() {
  has_header("openssl/ssl.h") || pkg_config_has("openssl")
}

# libssh2 is optional: without it libgit2 cannot do SSH, but HTTPS works.
libssh2_available <- function() {
  has_header("libssh2.h") || pkg_config_has("libssh2")
}

# What is needed to build, as words for a message. Empty when all is present.
missing_build_tools <- function() {
  required <- c("git", "cmake", "make")
  has_tool <- nzchar(Sys.which(required))
  has_compiler <- any(nzchar(Sys.which(c("cc", "gcc"))))
  c(
    required[!has_tool],
    if (!has_compiler) "a C compiler",
    if (!openssl_headers()) "the OpenSSL development files"
  )
}

# Run a command, returning what it printed. On failure, say what was being done
# and show the end of its output, which is where compilers put the reason.
libgit2_run <- function(command, args, wd = NULL, what) {
  res <- processx::run(
    command,
    args,
    wd = wd,
    error_on_status = FALSE,
    timeout = 3600
  )
  if (res$status != 0L) {
    out <- strsplit(trimws(paste(res$stdout, res$stderr)), "\n")[[1]]
    last <- paste(utils::tail(out, 8), collapse = "\n")
    cli::cli_abort(c(
      "Could not {what}.",
      "i" = "The last lines it printed:",
      "x" = "{last}"
    ))
  }
  trimws(res$stdout)
}

#' Build libgit2 for the gert package, for servers that lack it
#'
#' easygit does its Git work through the 'gert' package, and gert needs the
#' libgit2 library. On Windows and macOS gert brings its own. On Linux it uses
#' the one the system provides, so a gert installed as a ready-made binary can
#' fail to load with the message
#' `libgit2.so.1.7: cannot open shared object file: No such file or directory`.
#' That happens on shared servers such as Posit Workbench when the binary was
#' built on a system with a newer libgit2 than the server has. It can happen
#' even though `install.packages("gert")` appeared to succeed: installing a
#' binary only unpacks it, and the missing library is not noticed until gert is
#' first loaded.
#'
#' `git.setup_libgit2()` fixes that without administrator rights. It downloads
#' libgit2 (version 1.7.2, checked against its known commit), compiles it, and
#' installs it into R's per-user data folder for easygit
#' (`tools::R_user_dir("easygit", "data")`), which survives updates to easygit
#' and R packages. It then adds one line, `EASYGIT_LIBGIT2`, to your `.Renviron` so every new R
#' session loads that copy before gert needs it. Nothing else on the system is
#' changed.
#'
#' It needs `git`, `cmake`, `make`, a C compiler and the OpenSSL development
#' files, and a connection to github.com. It says what is missing before it
#' does anything. Building takes a few minutes. If libssh2 is installed, SSH
#' remotes work through gert; if not, libgit2 is built without SSH and only
#' HTTPS remotes work through gert.
#'
#' Run it once, from R, on the server. It does nothing on Windows or macOS, and
#' nothing if gert already loads.
#'
#' @param confirm Ask before downloading and building. Set `FALSE` only in
#'   scripts.
#' @param dir Where to install libgit2. The default is a `libgit2` folder inside
#'   `tools::R_user_dir("easygit", "data")`; use this to put it somewhere else,
#'   such as `"~/opt/libgit2-1.7.2"`.
#' @return Invisibly, the path of the library file, or `FALSE` if there was
#'   nothing to do.
#' @examples
#' \dontrun{
#' git.setup_libgit2()
#' }
#' @export
git.setup_libgit2 <- function(confirm = TRUE, dir = libgit2_dir()) {
  if (!is_linux()) {
    cli::cli_abort(c(
      "This is only needed on Linux.",
      "i" = "The Windows and macOS builds of gert include libgit2."
    ))
  }
  if (is.na(gert_problem())) {
    cli::cli_alert_success(
      "The gert package already works here, so there is nothing to set up."
    )
    return(invisible(FALSE))
  }
  missing <- missing_build_tools()
  if (length(missing)) {
    cli::cli_abort(c(
      "Building libgit2 needs {.val {missing}}, which {?is/are} not installed here.",
      "i" = "Ask your administrator to install what is missing, or to install the system library {.file {libgit2_soname}}."
    ))
  }

  ssh <- libssh2_available()
  confirm_action(
    what = paste0(
      "download libgit2 ",
      libgit2_version,
      " from github.com, compile it, and install it in ",
      dir
    ),
    details = c(
      "Compiling takes a few minutes.",
      paste0("Adds one line (EASYGIT_LIBGIT2) to ", renviron_path(), "."),
      if (!ssh) {
        "libssh2 was not found, so it is built without SSH. HTTPS remotes will work."
      }
    ),
    confirm = confirm
  )

  work <- tempfile("libgit2-")
  dir.create(work)
  on.exit(unlink(work, recursive = TRUE), add = TRUE)
  src <- file.path(work, "src")
  build <- file.path(work, "build")

  cli::cli_alert_info("Downloading libgit2 {libgit2_version} from github.com.")
  libgit2_run(
    "git",
    c(
      "clone",
      "--quiet",
      "--depth",
      "1",
      "--branch",
      paste0("v", libgit2_version),
      "https://github.com/libgit2/libgit2",
      src
    ),
    what = "download libgit2"
  )
  head <- libgit2_run(
    "git",
    c("rev-parse", "HEAD"),
    wd = src,
    what = "check the download"
  )
  if (!identical(head, libgit2_commit)) {
    cli::cli_abort(c(
      "The download ({.val {substr(head, 1, 7)}}) does not match the release easygit expects ({.val {substr(libgit2_commit, 1, 7)}}), so it was not built.",
      "i" = "Nothing was installed."
    ))
  }

  cli::cli_alert_info("Compiling. This takes a few minutes.")
  libgit2_run(
    "cmake",
    c(
      "-S",
      src,
      "-B",
      build,
      "-DCMAKE_BUILD_TYPE=Release",
      paste0("-DCMAKE_INSTALL_PREFIX=", dir),
      "-DCMAKE_INSTALL_LIBDIR=lib",
      "-DBUILD_SHARED_LIBS=ON",
      "-DBUILD_TESTS=OFF",
      "-DBUILD_CLI=OFF",
      "-DUSE_HTTPS=OpenSSL",
      paste0("-DUSE_SSH=", if (ssh) "libssh2" else "OFF")
    ),
    what = "configure libgit2"
  )
  libgit2_run(
    "cmake",
    c("--build", build, "--parallel", as.character(getOption("Ncpus", 2L))),
    what = "compile libgit2"
  )
  libgit2_run("cmake", c("--install", build), what = "install libgit2")

  lib <- file.path(dir, "lib", libgit2_soname)
  if (!file.exists(lib)) {
    cli::cli_abort(
      "The build finished, but {.file {lib}} was not created."
    )
  }

  Sys.setenv(EASYGIT_LIBGIT2 = lib)
  load_libgit2()
  problem <- gert_problem()
  if (!is.na(problem)) {
    Sys.unsetenv("EASYGIT_LIBGIT2")
    cli::cli_abort(c(
      "libgit2 was built, but the gert package still would not load.",
      "x" = "{problem}",
      "i" = "Nothing was added to your .Renviron."
    ))
  }

  renviron_set("EASYGIT_LIBGIT2", lib, note = "libgit2 for gert")
  hiding <- renviron_shadowed_by()
  custom <- !identical(
    normalizePath(dir, winslash = "/", mustWork = FALSE),
    normalizePath(libgit2_dir(), winslash = "/", mustWork = FALSE)
  )
  cli::cli_alert_success(
    "libgit2 {libgit2_version} is installed in {.file {dir}}, and gert now works."
  )
  cli::cli_alert_info(
    "Saved {.code EASYGIT_LIBGIT2} in {.file {renviron_path()}}, so new R sessions find it too."
  )
  if (!is.null(hiding) && custom) {
    cli::cli_alert_warning(
      "{.file {hiding}} in this folder hides that file when R starts here. Add {.code EASYGIT_LIBGIT2={lib}} to it too, or install into the default folder."
    )
  }
  if (!ssh) {
    cli::cli_alert_info(
      "It was built without SSH support, so gert can use HTTPS remotes only."
    )
  }
  invisible(lib)
}
