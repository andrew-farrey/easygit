test_that("git.help() lists the vocabulary and filters by topic", {
  expect_output(
    {
      res <- git.help()
    },
    "git.status"
  )
  expect_s3_class(res, "tbl_df")
  expect_named(res, c("group", "command", "description"))
  expect_true(all(c("git.commit(\"message\")", "git.auth()") %in% res$command))

  expect_output(
    {
      res <- git.help("branch")
    },
    "git.branch_new"
  )
  expect_true(all(grepl(
    "branch|merge|rebase",
    paste(res$command, res$description),
    ignore.case = TRUE
  )))
  expect_match(all_messages(git.help("zzzznothing")), "Nothing matches")
})

test_that("every exported git.* function appears in git.help()", {
  exports <- getNamespaceExports("easygit")
  exports <- exports[startsWith(exports, "git.")]
  catalog <- paste(command_catalog()$command, collapse = " ")
  listed <- vapply(
    exports,
    function(f) grepl(paste0(f, "("), catalog, fixed = TRUE),
    logical(1)
  )
  expect_equal(unname(exports[!listed]), character())
})

test_that("the load message is informative and can be silenced", {
  withr::local_options(easygit.quiet = FALSE)
  expect_message(
    .onAttach("lib", "easygit"),
    "version control from the R console"
  )
  expect_message(
    .onAttach("lib", "easygit"),
    "options\\(easygit.quiet = TRUE\\)"
  )

  withr::local_options(easygit.quiet = TRUE)
  expect_no_message(.onAttach("lib", "easygit"))
})

test_that("the load message reports the state of the current repository", {
  repo <- local_repo()
  write_file(repo, "a.R")
  withr::local_dir(repo)
  withr::local_options(easygit.quiet = FALSE)
  expect_message(
    .onAttach("lib", "easygit"),
    "on branch main, 1 uncommitted change"
  )
})

test_that("the load message counts commits that are not pushed", {
  repo <- local_repo(remote = TRUE)
  write_file(repo, "a.R")
  quiet(git.commit("One", repo = repo))
  write_file(repo, "b.R")
  quiet(git.commit("Two", repo = repo))
  withr::local_dir(repo)
  withr::local_options(easygit.quiet = FALSE)
  expect_message(.onAttach("lib", "easygit"), "2 commits not pushed")
})

test_that("the load message says why when the gert package cannot be loaded", {
  real <- base::loadNamespace
  testthat::local_mocked_bindings(
    loadNamespace = function(package, ...) {
      if (identical(package, "gert")) {
        stop(
          "unable to load shared object 'gert.so':\n  libgit2.so.1.7: cannot open shared object file"
        )
      }
      real(package, ...)
    },
    .package = "base"
  )
  withr::local_options(easygit.quiet = FALSE)
  msgs <- all_messages(.onAttach("lib", "easygit"))
  expect_match(msgs, "gert", fixed = TRUE)
  expect_match(msgs, "libgit2.so.1.7", fixed = TRUE)
  expect_match(msgs, "install.packages", fixed = TRUE)
  expect_false(grepl("Repository ", msgs, fixed = TRUE))
})

test_that("the load message warns when gert is older than easygit needs", {
  testthat::local_mocked_bindings(
    packageVersion = function(pkg, ...) package_version("2.0.1"),
    .package = "utils"
  )
  expect_match(gert_outdated(), "2.0.1", fixed = TRUE)
  expect_match(gert_outdated(), gert_floor, fixed = TRUE)
  withr::local_options(easygit.quiet = FALSE)
  msgs <- all_messages(.onAttach("lib", "easygit"))
  expect_match(msgs, "older than", fixed = TRUE)
})

test_that("a current gert raises no warning", {
  testthat::local_mocked_bindings(
    packageVersion = function(pkg, ...) package_version(gert_floor),
    .package = "utils"
  )
  expect_true(is.na(gert_outdated()))
})

test_that("DESCRIPTION asks for the same gert version the load check does", {
  imports <- utils::packageDescription("easygit", fields = "Imports")
  expect_match(
    imports,
    paste0("gert (>= ", gert_floor, ")"),
    fixed = TRUE
  )
})
