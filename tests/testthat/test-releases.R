gl_release <- function(tag, name = tag, notes = "") {
  list(
    tag_name = tag,
    name = name,
    description = notes,
    released_at = "2026-11-20T10:00:00.000Z",
    author = list(username = "ada"),
    upcoming_release = FALSE,
    assets = list(
      links = list(list(
        name = "data.zip",
        url = "https://gitlab.example.com/x/data.zip"
      )),
      sources = list(list(
        format = "zip",
        url = "https://gitlab.example.com/x/-/archive/v1/x-v1.zip"
      ))
    ),
    `_links` = list(
      self = paste0(
        "https://gitlab.example.com/team/sub/project/-/releases/",
        tag
      )
    )
  )
}

gh_release <- function(tag, id = 100, draft = FALSE, prerelease = FALSE) {
  list(
    id = id,
    tag_name = tag,
    name = paste("Release", tag),
    body = "Notes here.",
    draft = draft,
    prerelease = prerelease,
    published_at = "2026-11-20T10:00:00Z",
    author = list(login = "ada"),
    html_url = paste0("https://github.com/acme/widgets/releases/tag/", tag),
    assets = list(list(
      name = "figs.zip",
      size = 2048,
      browser_download_url = "https://github.com/acme/widgets/figs.zip"
    ))
  )
}

test_that("git.release() lists GitLab releases", {
  repo <- local_provider_repo()
  mock_api(list(
    "GET /releases" = json(list(
      gl_release("v1.1.0", "Trend figure", "Adds a figure."),
      gl_release("v1.0.0")
    ))
  ))
  res <- git.release()
  expect_equal(res$tag, c("v1.1.0", "v1.0.0"))
  expect_equal(res$title, c("Trend figure", "v1.0.0"))
  expect_equal(res$author, c("ada", "ada"))
  expect_equal(res$draft, c(FALSE, FALSE))
  expect_match(res$url[1], "releases/v1.1.0")
  out <- paste(capture.output(print(res)), collapse = "\n")
  expect_match(out, "v1.1.0")
  expect_match(out, "Trend figure")
})

test_that("git.release() lists GitHub releases and shows drafts", {
  repo <- local_provider_repo("https://github.com/acme/widgets.git")
  mock_api(list(
    "GET /repos/acme/widgets/releases" = json(list(
      gh_release("v2.0.0-rc1", 2, prerelease = TRUE),
      gh_release("v1.9.0", 1, draft = TRUE)
    ))
  ))
  res <- git.release()
  expect_equal(res$prerelease, c(TRUE, FALSE))
  expect_equal(res$draft, c(FALSE, TRUE))
  out <- paste(capture.output(print(res)), collapse = "\n")
  expect_match(out, "prerelease")
  expect_match(out, "draft")

  mock_api(list("GET /repos/acme/widgets/releases" = json(list())))
  expect_output(print(git.release()), "No releases yet")
})

test_that("git.release_show() reads the notes and the files", {
  repo <- local_provider_repo()
  mock_api(list(
    "GET /releases" = json(list(gl_release("v1.0.0", notes = "First stable.")))
  ))
  files <- git.release_show("v1.0.0")
  expect_equal(files$name[1], "data.zip")
  expect_equal(files$name[2], "x-v1.zip")
  out <- paste(capture.output(print(files)), collapse = "\n")
  expect_match(out, "First stable.")
  expect_match(out, "data.zip")
  expect_error(git.release_show("v9"), "No release has the tag")
  expect_error(git.release_show(), "tag")

  repo2 <- local_provider_repo("https://github.com/acme/widgets.git")
  mock_api(list(
    "GET /repos/acme/widgets/releases" = json(list(gh_release("v1.0.0")))
  ))
  files <- git.release_show("v1.0.0")
  expect_equal(files$name, "figs.zip")
  expect_equal(files$size, 2048)
})

test_that("git.release_new() needs the tag on the server, or a target", {
  repo <- local_provider_repo()
  seen <- mock_api(list(
    "GET /repository/tags/v3" = json(list(message = "404 Tag Not Found"), 404),
    "POST /releases" = json(gl_release("v3"), 201)
  ))
  withr::local_options(easygit.interactive = FALSE)
  expect_error(git.release_new("v3", confirm = FALSE), "not on")
  expect_error(git.release_new("v 3", confirm = FALSE), "without spaces")
  posts <- function() Filter(function(r) r$method == "POST", seen$log)
  expect_length(posts(), 0)

  expect_error(git.release_new("v3", target = "main"), "needs a human")
  msgs <- all_messages(git.release_new(
    "v3",
    title = "Third",
    notes = "Notes",
    target = "main",
    confirm = FALSE
  ))
  expect_match(msgs, "Published release v3")
  body <- posts()[[1]]$body
  expect_equal(body$tag_name, "v3")
  expect_equal(body$name, "Third")
  expect_equal(body$description, "Notes")
  expect_equal(body$ref, "main")

  expect_error(
    git.release_new("v3", draft = TRUE, target = "main", confirm = FALSE),
    "cannot be drafts"
  )
})

test_that("git.release_new() publishes a pushed tag on GitHub, as draft if asked", {
  repo <- local_provider_repo("https://github.com/acme/widgets.git")
  seen <- mock_api(list(
    "GET /repos/acme/widgets/git/ref/tags/v1" = json(list(
      ref = "refs/tags/v1"
    )),
    "POST /repos/acme/widgets/releases" = json(
      gh_release("v1", draft = TRUE),
      201
    )
  ))
  res <- quiet(git.release_new(
    "v1",
    notes = "Notes",
    draft = TRUE,
    prerelease = TRUE,
    confirm = FALSE
  ))
  post <- Filter(function(r) r$method == "POST", seen$log)[[1]]
  expect_true(post$body$draft)
  expect_true(post$body$prerelease)
  expect_equal(post$body$body, "Notes")
  expect_null(post$body$target_commitish)
  expect_equal(res$tag, "v1")
})

test_that("git.release_delete() keeps the tag unless asked, and asks harder if so", {
  repo <- local_provider_repo()
  seen <- mock_api(list(
    "DELETE /releases/v1.0.0" = json(list(), 200),
    "DELETE /repository/tags/v1.0.0" = json(list(), 204),
    "GET /releases" = json(list(gl_release("v1.0.0")))
  ))
  withr::local_options(easygit.interactive = FALSE)
  expect_error(git.release_delete("v1.0.0"), "needs a human")
  msgs <- all_messages(git.release_delete("v1.0.0", confirm = FALSE))
  expect_match(msgs, "Deleted release v1.0.0")
  deletes <- function() Filter(function(r) r$method == "DELETE", seen$log)
  expect_length(deletes(), 1)

  quiet(git.release_delete("v1.0.0", delete_tag = TRUE, confirm = FALSE))
  expect_length(deletes(), 3)
  expect_match(deletes()[[3]]$url, "repository/tags/v1.0.0")

  # The tag removal is the dangerous part: it asks twice
  local_answers("y", "I understand")
  quiet(git.release_delete("v1.0.0", delete_tag = TRUE))
  expect_length(deletes(), 5)

  repo2 <- local_provider_repo("https://github.com/acme/widgets.git")
  seen <- mock_api(list(
    "DELETE /repos/acme/widgets/releases/100" = json(list(), 204),
    "GET /repos/acme/widgets/releases" = json(list(gh_release("v1.0.0", 100)))
  ))
  quiet(git.release_delete("v1.0.0", confirm = FALSE))
  expect_match(
    Filter(function(r) r$method == "DELETE", seen$log)[[1]]$url,
    "releases/100$"
  )
})
