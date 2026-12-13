# A copy of libgit2 built into the user's own folder, for servers where the
# gert package cannot find the system one. Nothing here touches the network or
# compiles anything: the external commands are replaced with recorders.

#
# `rec$trace` is the ordered list of steps the setup took. The library file is
# created only when the pretend "install" step runs, as the real one would, so
# a setup that loads or registers it too early would find nothing there.
# `installs = FALSE` makes the install leave no library behind.
local_build_world <- function(
  env = parent.frame(),
  problems = c("libgit2.so.1.7: cannot open shared object file", NA),
  ssh = FALSE,
  head = libgit2_commit,
  installs = TRUE
) {
  rec <- new.env()
  rec$calls <- list()
  rec$trace <- character()
  rec$asked <- 0L
  rec$loaded <- character()
  rec$present_at_load <- logical()
  dir <- withr::local_tempdir(.local_envir = env)
  lib <- file.path(dir, "lib", "libgit2.so.1.7")
  withr::local_options(
    easygit.renviron = withr::local_tempfile(.local_envir = env),
    .local_envir = env
  )
  withr::local_envvar(EASYGIT_LIBGIT2 = NA, .local_envir = env)
  step <- function(name) rec$trace <- c(rec$trace, name)
  real_renviron_set <- renviron_set
  testthat::local_mocked_bindings(
    is_linux = function() TRUE,
    missing_build_tools = function() character(),
    libssh2_available = function() ssh,
    libgit2_run = function(command, args, wd = NULL, what) {
      rec$calls[[length(rec$calls) + 1L]] <- c(command, args)
      if (identical(command, "git") && identical(args[1], "clone")) {
        step("clone")
      } else if (identical(args[1:2], c("rev-parse", "HEAD"))) {
        step("verify")
        return(head)
      } else if (identical(args[1], "-S")) {
        step("configure")
      } else if (identical(args[1], "--build")) {
        step("build")
      } else if (identical(args[1], "--install")) {
        step("install")
        if (installs) {
          dir.create(dirname(lib), showWarnings = FALSE)
          file.create(lib)
        }
      }
      ""
    },
    gert_problem = function() {
      step("probe")
      rec$asked <- rec$asked + 1L
      problems[min(rec$asked, length(problems))] |> as.character()
    },
    load_libgit2 = function() {
      step("load")
      rec$loaded <- c(rec$loaded, Sys.getenv("EASYGIT_LIBGIT2"))
      rec$present_at_load <- c(rec$present_at_load, file.exists(lib))
      TRUE
    },
    renviron_set = function(...) {
      step("register")
      real_renviron_set(...)
    },
    .env = env
  )
  rec$dir <- dir
  rec
}

called <- function(rec, pattern) {
  any(vapply(
    rec$calls,
    \(call) grepl(pattern, paste(call, collapse = " ")),
    logical(1)
  ))
}

test_that("load_libgit2() does nothing when no library is registered", {
  rec <- new.env()
  testthat::local_mocked_bindings(
    dyn.load = function(...) {
      rec$hit <- TRUE
    },
    .package = "base"
  )
  empty <- withr::local_tempdir()
  testthat::local_mocked_bindings(libgit2_dir = function() empty)
  withr::local_envvar(EASYGIT_LIBGIT2 = NA)
  expect_false(load_libgit2())
  withr::local_envvar(EASYGIT_LIBGIT2 = file.path(tempdir(), "gone.so"))
  expect_false(load_libgit2())
  expect_null(rec$hit)
})

test_that("load_libgit2() loads the registered file for every later library", {
  lib <- withr::local_tempfile(fileext = ".so")
  file.create(lib)
  rec <- new.env()
  testthat::local_mocked_bindings(
    dyn.load = function(x, local = TRUE, ...) {
      rec$x <- x
      rec$local <- local
    },
    .package = "base"
  )
  withr::local_envvar(EASYGIT_LIBGIT2 = lib)
  expect_true(load_libgit2())
  expect_equal(rec$x, lib)
  expect_false(rec$local)
})

test_that("load_libgit2() finds the default install even with no variable set", {
  dir <- withr::local_tempdir()
  dir.create(file.path(dir, "lib"))
  file.create(file.path(dir, "lib", libgit2_soname))
  rec <- new.env()
  testthat::local_mocked_bindings(libgit2_dir = function() dir)
  testthat::local_mocked_bindings(
    dyn.load = function(x, ...) {
      rec$x <- x
    },
    .package = "base"
  )
  withr::local_envvar(EASYGIT_LIBGIT2 = NA)
  expect_true(load_libgit2())
  expect_equal(rec$x, file.path(dir, "lib", libgit2_soname))
})

test_that("load_libgit2() never stops the package from loading", {
  lib <- withr::local_tempfile(fileext = ".so")
  file.create(lib)
  testthat::local_mocked_bindings(
    dyn.load = function(...) stop("not a shared object"),
    .package = "base"
  )
  withr::local_envvar(EASYGIT_LIBGIT2 = lib)
  expect_false(load_libgit2())
})

test_that("easygit loads the registered libgit2 before anything uses gert", {
  rec <- new.env()
  testthat::local_mocked_bindings(
    load_libgit2 = function() {
      rec$ran <- TRUE
    }
  )
  .onLoad("lib", "easygit")
  expect_true(rec$ran)
})

test_that("libgit2_run() reports the end of a command's output when it fails", {
  testthat::local_mocked_bindings(
    run = function(command, args, wd, ...) {
      list(status = 1L, stdout = "", stderr = "first\nCMake Error: no OpenSSL")
    },
    .package = "processx"
  )
  expect_error(
    libgit2_run("cmake", "--build", what = "compile libgit2"),
    "compile libgit2.*no OpenSSL"
  )
  testthat::local_mocked_bindings(
    run = function(command, args, wd, ...) {
      list(status = 0L, stdout = "abc\n", stderr = "")
    },
    .package = "processx"
  )
  expect_equal(libgit2_run("git", "rev-parse", what = "check"), "abc")
})

test_that("missing_build_tools() names what is absent", {
  testthat::local_mocked_bindings(
    Sys.which = function(names) {
      have <- c(git = "/usr/bin/git", make = "/usr/bin/make")
      out <- have[names]
      out[is.na(out)] <- ""
      stats::setNames(out, names)
    },
    .package = "base"
  )
  testthat::local_mocked_bindings(openssl_headers = function() FALSE)
  expect_equal(
    missing_build_tools(),
    c("cmake", "a C compiler", "the OpenSSL development files")
  )
  testthat::local_mocked_bindings(
    Sys.which = function(names) {
      stats::setNames(rep("/usr/bin/x", length(names)), names)
    },
    .package = "base"
  )
  testthat::local_mocked_bindings(openssl_headers = function() TRUE)
  expect_equal(missing_build_tools(), character())
})

test_that("it is only offered on Linux", {
  testthat::local_mocked_bindings(is_linux = function() FALSE)
  expect_error(git.setup_libgit2(), "Linux")
})

test_that("it does nothing when gert already works", {
  rec <- local_build_world(problems = NA)
  msgs <- all_messages({
    res <- git.setup_libgit2(confirm = FALSE, dir = rec$dir)
  })
  expect_match(msgs, "already works")
  expect_false(res)
  expect_length(rec$calls, 0)
})

test_that("it lists every missing build tool at once", {
  local_build_world()
  testthat::local_mocked_bindings(
    missing_build_tools = function() c("cmake", "a C compiler")
  )
  expect_error(
    quiet(git.setup_libgit2(confirm = FALSE)),
    "cmake.*C compiler"
  )
})

test_that("it asks first, naming where it will download from and write to", {
  rec <- local_build_world()
  local_answers("n")
  expect_error(
    quiet_out(quiet(git.setup_libgit2(dir = rec$dir))),
    class = "easygit_canceled"
  )
  expect_length(rec$calls, 0)
})

test_that("a download that is not the pinned release is refused", {
  rec <- local_build_world(head = "0123456789abcdef")
  expect_error(
    quiet(git.setup_libgit2(confirm = FALSE, dir = rec$dir)),
    "does not match"
  )
  expect_false(called(rec, "cmake"))
  expect_equal(rec$trace, c("probe", "clone", "verify"))
  expect_equal(Sys.getenv("EASYGIT_LIBGIT2"), "")
})

test_that("it builds, loads and registers the library, in that order", {
  rec <- local_build_world()
  msgs <- all_messages({
    res <- git.setup_libgit2(confirm = FALSE, dir = rec$dir)
  })
  lib <- file.path(rec$dir, "lib", "libgit2.so.1.7")

  # Ask first whether gert works, then download, check the download, configure,
  # compile and install; only then load the library, ask gert again, and write
  # the .Renviron line.
  expect_equal(
    rec$trace,
    c(
      "probe",
      "clone",
      "verify",
      "configure",
      "build",
      "install",
      "load",
      "probe",
      "register"
    )
  )
  expect_true(rec$present_at_load)

  expect_called <- \(pattern) expect_true(called(rec, pattern), info = pattern)
  expect_called(
    "^git clone .*--branch v1.7.2 https://github.com/libgit2/libgit2"
  )
  expect_called("rev-parse HEAD")
  expect_called("-DCMAKE_INSTALL_PREFIX=")
  expect_true(any(grepl(rec$dir, unlist(rec$calls), fixed = TRUE)))
  expect_called("-DBUILD_TESTS=OFF")
  expect_called("-DUSE_SSH=OFF")
  expect_called("--build")
  expect_called("--install")
  expect_equal(res, lib)
  expect_equal(rec$loaded, lib)
  expect_equal(Sys.getenv("EASYGIT_LIBGIT2"), lib)
  expect_true(
    paste0("EASYGIT_LIBGIT2=", lib) %in% readLines(renviron_path())
  )
  expect_match(msgs, "gert now works")
  expect_match(msgs, "SSH", fixed = TRUE)
})

test_that("SSH support is built in when libssh2 is present", {
  rec <- local_build_world(ssh = TRUE)
  msgs <- all_messages(git.setup_libgit2(confirm = FALSE, dir = rec$dir))
  expect_true(called(rec, "-DUSE_SSH=libssh2"))
  expect_false(grepl("without SSH", msgs, fixed = TRUE))
})

test_that("a library that still does not let gert load is not registered", {
  rec <- local_build_world(problems = "still broken")
  expect_error(
    quiet(git.setup_libgit2(confirm = FALSE, dir = rec$dir)),
    "still broken"
  )
  expect_equal(Sys.getenv("EASYGIT_LIBGIT2"), "")
  expect_false("register" %in% rec$trace)
  expect_equal(utils::tail(rec$trace, 2), c("load", "probe"))
  expect_false(
    file.exists(renviron_path()) &&
      any(grepl(
        "EASYGIT_LIBGIT2",
        readLines(renviron_path()),
        fixed = TRUE
      ))
  )
})

test_that("a build that left no library file is reported", {
  rec <- local_build_world(installs = FALSE)
  expect_error(
    quiet(git.setup_libgit2(confirm = FALSE, dir = rec$dir)),
    "libgit2.so.1.7"
  )
  expect_equal(utils::tail(rec$trace, 1), "install")
  expect_length(rec$loaded, 0)
  expect_false("register" %in% rec$trace)
})

test_that("the registered line can be removed like the token lines", {
  withr::local_options(easygit.renviron = withr::local_tempfile())
  renviron_set(
    "EASYGIT_LIBGIT2",
    "/x/libgit2.so.1.7",
    note = "libgit2 for gert"
  )
  expect_match(readLines(renviron_path())[1], "^# easygit: libgit2 for gert")
  expect_true(renviron_unset("EASYGIT_LIBGIT2"))
  expect_false(any(grepl("easygit", readLines(renviron_path()))))
})

test_that("the default install folder is R's per-user data folder, never /opt", {
  expect_equal(
    libgit2_dir(),
    file.path(tools::R_user_dir("easygit", "data"), "libgit2")
  )
  expect_false(startsWith(libgit2_dir(), "/opt"))
})

test_that("a library is looked up with pkg-config, or pkgconf where that is all there is", {
  rec <- new.env()
  testthat::local_mocked_bindings(
    run = function(command, args, ...) {
      rec$command <- command
      rec$args <- args
      list(status = 0L)
    },
    .package = "processx"
  )
  testthat::local_mocked_bindings(
    Sys.which = function(names) {
      stats::setNames(c("", "/usr/bin/pkgconf")[seq_along(names)], names)
    },
    .package = "base"
  )
  expect_true(pkg_config_has("libssh2"))
  expect_equal(rec$command, "pkgconf")
  expect_equal(rec$args, c("--exists", "libssh2"))

  testthat::local_mocked_bindings(
    Sys.which = function(names) stats::setNames(rep("", length(names)), names),
    .package = "base"
  )
  expect_false(pkg_config_has("libssh2"))
})

test_that("a development library is found by its header when pkg-config is absent", {
  root <- withr::local_tempdir()
  dir.create(file.path(root, "openssl"))
  file.create(file.path(root, "openssl", "ssl.h"))
  expect_true(has_header("openssl/ssl.h", roots = root))
  expect_false(has_header("libssh2.h", roots = root))

  testthat::local_mocked_bindings(
    has_header = function(path, ...) identical(path, "libssh2.h"),
    pkg_config_has = function(name) FALSE
  )
  expect_true(libssh2_available())
  expect_false(openssl_headers())
  testthat::local_mocked_bindings(
    has_header = function(path, ...) FALSE,
    pkg_config_has = function(name) identical(name, "openssl")
  )
  expect_true(openssl_headers())
  expect_false(libssh2_available())
})

test_that("a project .Renviron that hides the registration is pointed out", {
  rec <- local_build_world()
  testthat::local_mocked_bindings(
    renviron_shadowed_by = function() "/work/project/.Renviron"
  )
  msgs <- all_messages({
    git.setup_libgit2(confirm = FALSE, dir = rec$dir)
  })
  expect_match(msgs, "/work/project/.Renviron", fixed = TRUE)
  expect_match(msgs, "EASYGIT_LIBGIT2=", fixed = TRUE)
})

test_that("the default install needs no .Renviron line, so no warning", {
  rec <- local_build_world()
  testthat::local_mocked_bindings(
    libgit2_dir = function() rec$dir,
    renviron_shadowed_by = function() "/work/project/.Renviron"
  )
  msgs <- all_messages({
    git.setup_libgit2(confirm = FALSE)
  })
  expect_false(grepl("/work/project", msgs, fixed = TRUE))
})
