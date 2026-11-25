# Make the test run hermetic, whatever session it is started from.
#
# * Never interactive: easygit asks questions when a person is present, and a
#   test that unexpectedly asks would block (or need a human to answer) when the
#   suite is run from an interactive RStudio session. Tests that exercise the
#   questions switch this on themselves, with scripted answers.
# * Never touch the real settings or the real ~/.Renviron: point them at
#   throwaway locations.
#
# local_options() inside teardown_env() puts everything back when the run ends,
# so nothing is left behind in the session of whoever ran devtools::test().
withr::local_options(
  easygit.quiet = TRUE,
  easygit.interactive = FALSE,
  easygit.config_dir = file.path(tempdir(), "easygit-config"),
  easygit.renviron = file.path(tempdir(), "easygit-test-Renviron"),
  easygit.providers = NULL,
  .local_envir = testthat::teardown_env()
)
