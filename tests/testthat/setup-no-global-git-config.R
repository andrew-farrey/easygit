# No test may change the real global Git configuration (~/.gitconfig), which
# belongs to whoever runs the suite. libgit2 ignores GIT_CONFIG_GLOBAL and a
# changed HOME, so the only safe protection is to refuse the write. A test that
# needs a global setting uses local_global_config() instead.
#
# Reading is replaced too, so a test never depends on the settings of the
# machine it runs on.
testthat::local_mocked_bindings(
  git_config_global = function() {
    tibble::tibble(
      name = character(),
      value = character(),
      level = character()
    )
  },
  git_config_global_set = function(name, value) {
    stop(
      "A test tried to write the real global Git configuration (",
      name,
      "). Use local_global_config() instead.",
      call. = FALSE
    )
  },
  .package = "gert",
  .env = testthat::teardown_env()
)
