gl_group <- function(
  id = 7,
  full_path = "lab/field-team",
  name = "Field Team",
  visibility = "private"
) {
  list(
    id = id,
    full_path = full_path,
    name = name,
    visibility = visibility,
    description = "",
    web_url = paste0("https://gitlab.example.com/groups/", full_path)
  )
}

test_that("a subgroup is created inside its parent, with a path made from the name", {
  local_signed_in()
  seen <- mock_api(list(
    "GET /groups/lab" = json(gl_group(3, "lab", "Lab")),
    "POST /groups" = json(gl_group(), 201)
  ))
  msgs <- all_messages({
    out <- git.group_new(
      "Field Team",
      parent = "lab",
      description = "Surveys",
      host = "gitlab.example.com",
      confirm = FALSE
    )
  })
  post <- Filter(function(r) r$method == "POST", seen$log)[[1]]
  expect_equal(post$body$name, "Field Team")
  expect_equal(post$body$path, "field-team")
  expect_equal(post$body$parent_id, 3)
  expect_equal(post$body$visibility, "private")
  expect_equal(post$body$description, "Surveys")
  expect_equal(out$group, "lab/field-team")
  expect_equal(out$id, 7)
  expect_match(msgs, "Created subgroup")
  expect_match(flat(msgs), "git.project_new")
})

test_that("a top-level group sends no parent, and a nested parent is looked up by its full path", {
  local_signed_in()
  seen <- mock_api(list(
    "GET /groups/lab%2Fteam" = json(gl_group(9, "lab/team", "Team")),
    "POST /groups" = json(gl_group(), 201)
  ))
  quiet(git.group_new(
    "Deep",
    parent = "lab/team",
    path = "deep-one",
    host = "gitlab.example.com",
    confirm = FALSE
  ))
  post <- Filter(function(r) r$method == "POST", seen$log)[[1]]
  expect_equal(post$body$parent_id, 9)
  expect_equal(post$body$path, "deep-one")

  seen <- mock_api(list("POST /groups" = json(gl_group(1, "lab", "Lab"), 201)))
  msgs <- all_messages(
    git.group_new("Lab", host = "gitlab.example.com", confirm = FALSE)
  )
  expect_null(seen$log[[1]]$body$parent_id)
  expect_match(msgs, "Created group")
})

test_that("creating a group asks first, and refuses in scripts", {
  local_signed_in()
  seen <- mock_api(list("POST /groups" = json(gl_group(), 201)))
  withr::local_options(easygit.interactive = FALSE)
  expect_error(
    git.group_new("Field Team", host = "gitlab.example.com"),
    "needs a human"
  )
  expect_length(seen$log, 0)
  withr::local_options(easygit.interactive = TRUE)
  local_answers("n")
  expect_error(
    quiet(git.group_new("Field Team", host = "gitlab.example.com")),
    "Canceled"
  )
  expect_length(seen$log, 0)
})

test_that("an unknown parent, or a refusal, is explained", {
  local_signed_in()
  mock_api(list(
    "GET /groups/nope" = json(list(message = "404 Not found"), 404)
  ))
  expect_error(
    git.group_new(
      "X",
      parent = "nope",
      host = "gitlab.example.com",
      confirm = FALSE
    ),
    "Could not find the group"
  )

  mock_api(list(
    "POST /groups" = json(list(message = "You don't have permission"), 403)
  ))
  err <- expect_error(
    git.group_new("X", host = "gitlab.example.com", confirm = FALSE),
    "would not create"
  )
  expect_match(flat(conditionMessage(err)), "Maintainer or Owner")
})

test_that("group names and paths are validated before anything is sent", {
  expect_error(git.group_new(), "needs a name")
  expect_error(git.group_new(""), "needs a name")
  local_signed_in()
  seen <- mock_api(list("POST /groups" = json(gl_group(), 201)))
  expect_error(
    git.group_new("!!!", host = "gitlab.example.com", confirm = FALSE),
    "web address"
  )
  expect_length(seen$log, 0)
  expect_equal(group_slug("  Field Team (2026)! "), "field-team-2026")
})

test_that("GitHub cannot create or delete organizations, and says what to do", {
  local_signed_in()
  err <- expect_error(
    git.group_new("Field Team", host = "github.com", confirm = FALSE),
    "no subgroups"
  )
  expect_match(flat(conditionMessage(err)), "organizations/plan")
  err <- expect_error(
    git.group_delete("lab", host = "github.com", confirm = FALSE),
    "cannot be deleted"
  )
  expect_match(flat(conditionMessage(err)), "Danger zone")
})

test_that("git.group_list() lists GitLab groups and subgroups", {
  local_signed_in()
  seen <- mock_api(list(
    "GET /groups/lab/descendant_groups" = json(list(
      gl_group(7, "lab/field-team", "Field Team")
    )),
    "GET /groups" = json(list(
      gl_group(3, "lab", "Lab"),
      gl_group(7, "lab/field-team", "Field Team", "internal")
    ))
  ))
  all <- git.group_list(host = "gitlab.example.com")
  expect_equal(all$group, c("lab", "lab/field-team"))
  expect_equal(all$visibility, c("private", "internal"))
  expect_match(seen$log[[1]]$url, "min_access_level=10")
  out <- paste(capture.output(print(all)), collapse = "\n")
  expect_match(out, "lab/field-team")

  sub <- git.group_list(parent = "lab", host = "gitlab.example.com")
  expect_equal(sub$group, "lab/field-team")
  expect_match(seen$log[[2]]$url, "/groups/lab/descendant_groups")

  mock_api(list("GET /groups" = json(list())))
  empty <- git.group_list(host = "gitlab.example.com")
  expect_equal(nrow(empty), 0)
  expect_match(capture.output(print(empty)), "No groups found")
})

test_that("on GitHub, git.group_list() lists organizations, and subgroups do not exist", {
  local_signed_in()
  mock_api(list(
    "GET /user/orgs" = json(list(
      list(login = "acme", description = "Acme Inc"),
      list(login = "lab", description = "A lab")
    ))
  ))
  orgs <- git.group_list(host = "github.com")
  expect_equal(orgs$group, c("acme", "lab"))
  expect_equal(orgs$url, c("https://github.com/acme", "https://github.com/lab"))
  expect_equal(git.group_list(search = "LA", host = "github.com")$group, "lab")
  expect_error(
    git.group_list(parent = "acme", host = "github.com"),
    "no subgroups"
  )
})

test_that("deleting a group asks twice, names what goes with it, and needs the path typed", {
  local_signed_in()
  seen <- mock_api(list(
    "GET /groups/lab%2Ffield-team" = json(gl_group()),
    "DELETE /groups/7" = json(list(message = "202 Accepted"), 202)
  ))
  deletes <- function() Filter(function(r) r$method == "DELETE", seen$log)

  withr::local_options(easygit.interactive = FALSE)
  expect_error(
    git.group_delete("lab/field-team", host = "gitlab.example.com"),
    "needs a human"
  )
  expect_length(deletes(), 0)

  withr::local_options(easygit.interactive = TRUE)
  local_answers("y", "I understand", "wrong/path")
  expect_error(
    quiet(git.group_delete("lab/field-team", host = "gitlab.example.com")),
    "not the group's path"
  )
  expect_length(deletes(), 0)

  local_answers("y", "I understand", "lab/field-team")
  out <- capture.output({
    msgs <- all_messages(
      git.group_delete("lab/field-team", host = "gitlab.example.com")
    )
  })
  expect_length(deletes(), 1)
  expect_match(flat(msgs), "every subgroup and project")
  expect_match(msgs, "Deleted")
})
