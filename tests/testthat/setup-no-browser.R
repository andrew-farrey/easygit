# No test may open a real browser tab. A test that reaches the browser without
# mocking browse_url() or utils::browseURL() fails here instead of popping up
# a page on the machine running the suite.
withr::local_options(
  browser = function(url) {
    stop("A test tried to open a browser at ", url, call. = FALSE)
  },
  .local_envir = teardown_env()
)
