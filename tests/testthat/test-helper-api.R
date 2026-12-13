# The mocked-HTTP helper must work with every httr2 version DESCRIPTION allows.
# httr2 added req_get_method() in 1.2.0, so the helper reads the method itself.

test_that("request_method() names the method a request will use", {
  req <- httr2::request("https://example.test/x")
  expect_equal(request_method(req), "GET")
  expect_equal(
    request_method(httr2::req_body_json(req, list(a = 1))),
    "POST"
  )
  expect_equal(request_method(httr2::req_method(req, "DELETE")), "DELETE")
  expect_equal(
    request_method(httr2::req_method(
      httr2::req_body_json(req, list(a = 1)),
      "PATCH"
    )),
    "PATCH"
  )
})

test_that("request_method() agrees with httr2 where httr2 can say", {
  skip_if_not(exists("req_get_method", envir = asNamespace("httr2")))
  req <- httr2::request("https://example.test/x")
  for (r in list(
    req,
    httr2::req_body_json(req, list(a = 1)),
    httr2::req_method(req, "PUT"),
    httr2::req_method(httr2::req_body_json(req, list(a = 1)), "PATCH")
  )) {
    expect_equal(request_method(r), httr2::req_get_method(r))
  }
})

test_that("mock_api() never calls httr2::req_get_method()", {
  skip_if_not(exists("req_get_method", envir = asNamespace("httr2")))
  testthat::local_mocked_bindings(
    req_get_method = function(req) stop("this httr2 is too old for that"),
    .package = "httr2"
  )
  seen <- mock_api(list(
    "GET example.test" = json(list(ok = TRUE)),
    "POST example.test" = json(list(made = TRUE))
  ))
  got <- httr2::req_perform(httr2::request("https://example.test/x"))
  expect_true(httr2::resp_body_json(got)$ok)
  made <- httr2::req_perform(
    httr2::req_body_json(httr2::request("https://example.test/y"), list(a = 1))
  )
  expect_true(httr2::resp_body_json(made)$made)
  expect_equal(
    vapply(seen$log, \(entry) entry$method, character(1)),
    c("GET", "POST")
  )
})
