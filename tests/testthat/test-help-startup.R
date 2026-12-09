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
