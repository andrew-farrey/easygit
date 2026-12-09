write_manifest <- function(dir, lines) {
  writeLines(lines, file.path(dir, "template.yml"))
}

make_project <- function(env = parent.frame()) {
  dir <- withr::local_tempdir(.local_envir = env)
  write_file(dir, "README.md", "template readme")
  write_file(dir, "README.project.md", "project readme")
  write_file(dir, "project.Rproj", "Version: 1.0")
  write_file(
    dir,
    "config/project.R",
    c("project <- list(", "  name = \"example-project\"", ")")
  )
  write_file(dir, "a/.gitkeep", "")
  dir
}

full_manifest <- c(
  "skip:",
  "  - README.md",
  "  - \"**/.gitkeep\"",
  "rename:",
  "  README.project.md: README.md",
  "  project.Rproj: \"{{name}}.Rproj\"",
  "replace:",
  "  config/project.R:",
  "    - find: 'name = \"example-project\"'",
  "      with: 'name = \"{{name}}\"'"
)

test_that("no template.yml gives NULL", {
  dir <- withr::local_tempdir()
  expect_null(read_template_manifest(dir))
})

test_that("read fills defaults and warns on unknown keys", {
  dir <- withr::local_tempdir()
  write_manifest(dir, c("skip:", "  - x.txt"))
  m <- read_template_manifest(dir)
  expect_equal(m$skip, "x.txt")
  expect_length(m$rename, 0)
  expect_length(m$replace, 0)

  write_manifest(dir, c("skip:", "  - x.txt", "colour: red"))
  expect_warning(read_template_manifest(dir), "colour")
})

test_that("an unparsable template.yml aborts and names the file", {
  dir <- withr::local_tempdir()
  write_manifest(dir, c("skip: [unclosed", "rename: {"))
  expect_error(read_template_manifest(dir), "template.yml")
})

test_that("manifest_glob matches as documented", {
  hit <- \(pattern, path) grepl(manifest_glob(pattern), path)
  expect_true(hit("**/.gitkeep", ".gitkeep"))
  expect_true(hit("**/.gitkeep", "a/b/.gitkeep"))
  expect_true(hit("README.md", "README.md"))
  expect_false(hit("README.md", "docs/README.md"))
  expect_true(hit("*.Rproj", "x.Rproj"))
  expect_false(hit("*.Rproj", "a/x.Rproj"))
  expect_true(hit("data?.csv", "data1.csv"))
  expect_false(hit("data?.csv", "data/.csv"))
})

test_that("skip, rename and replace run in that order with {{name}}", {
  dir <- make_project()
  write_manifest(dir, full_manifest)
  m <- read_template_manifest(dir)
  out <- apply_template_manifest(dir, m, "ems-link")
  expect_equal(readLines(file.path(dir, "README.md")), "project readme")
  expect_true(file.exists(file.path(dir, "ems-link.Rproj")))
  expect_false(file.exists(file.path(dir, "project.Rproj")))
  expect_match(
    paste(readLines(file.path(dir, "config/project.R")), collapse = "\n"),
    "name = \"ems-link\"",
    fixed = TRUE
  )
  expect_false(file.exists(file.path(dir, "a/.gitkeep")))
  expect_named(out, c("skipped", "renamed", "replaced"))
})

test_that("paths that escape the project abort before anything changes", {
  bad <- c("../x", "/etc/x", "C:/x", "a\\b")
  for (path in bad) {
    dir <- make_project()
    m <- list(
      skip = "README.md",
      rename = stats::setNames("new.md", path),
      replace = list()
    )
    expect_error(apply_template_manifest(dir, m, "p"), "inside the project")
    expect_true(file.exists(file.path(dir, "README.md")))
  }
})

test_that("a replace whose text is missing warns and names the file", {
  dir <- make_project()
  m <- list(
    skip = character(),
    rename = character(),
    replace = list(
      "config/project.R" = list(list(find = "not there", with = "x"))
    )
  )
  expect_warning(apply_template_manifest(dir, m, "p"), "config/project.R")
})

test_that("replace keeps CRLF line endings", {
  dir <- withr::local_tempdir()
  path <- file.path(dir, "f.R")
  writeBin(charToRaw("a\r\nname = \"x\"\r\nb\r\n"), path)
  m <- list(
    skip = character(),
    rename = character(),
    replace = list(
      "f.R" = list(list(find = "name = \"x\"", with = "name = \"{{name}}\""))
    )
  )
  apply_template_manifest(dir, m, "proj")
  got <- rawToChar(readBin(path, "raw", file.size(path)))
  expect_equal(got, "a\r\nname = \"proj\"\r\nb\r\n")
})

test_that("a CRLF template.yml parses", {
  dir <- withr::local_tempdir()
  writeBin(charToRaw("skip:\r\n  - x.txt\r\n"), file.path(dir, "template.yml"))
  expect_equal(read_template_manifest(dir)$skip, "x.txt")
})

test_that("replace text is literal, backslashes included", {
  dir <- withr::local_tempdir()
  write_file(dir, "f.txt", "path = X")
  m <- list(
    skip = character(),
    rename = character(),
    replace = list("f.txt" = list(list(find = "X", with = "a\1\\b")))
  )
  apply_template_manifest(dir, m, "proj")
  expect_equal(readLines(file.path(dir, "f.txt")), "path = a\1\\b")
})

# Review fix pass ---------------------------------------------------------------

no_rules <- function(...) {
  utils::modifyList(
    list(skip = character(), rename = character(), replace = list()),
    list(...)
  )
}

test_that("a manifest cannot reach into .git", {
  for (bad in c(
    ".git/config",
    ".GIT/hooks/pre-commit",
    "a/.git/x",
    "GIT~1/config"
  )) {
    dir <- make_project()
    write_file(dir, "cfg.txt", "x")
    as_target <- no_rules(rename = stats::setNames(bad, "cfg.txt"))
    expect_error(
      apply_template_manifest(dir, as_target, "p"),
      "inside the project"
    )
    expect_true(file.exists(file.path(dir, "cfg.txt")))

    as_source <- no_rules(rename = stats::setNames("x.txt", bad))
    expect_error(
      apply_template_manifest(dir, as_source, "p"),
      "inside the project"
    )

    as_replace <- no_rules(
      replace = stats::setNames(list(list(list(find = "a", with = "b"))), bad)
    )
    expect_error(
      apply_template_manifest(dir, as_replace, "p"),
      "inside the project"
    )
  }
})

test_that("symbolic links in a project are found and refused", {
  dir <- make_project()
  fake <- \(paths) {
    out <- rep("", length(paths))
    out[basename(paths) == "README.project.md"] <- "/home/user/.Renviron"
    out
  }
  expect_equal(find_symlinks(dir, readlink = fake), "README.project.md")
  expect_error(refuse_symlinks(dir, readlink = fake), "symbolic link")
  expect_length(
    find_symlinks(dir, readlink = \(paths) rep("", length(paths))),
    0
  )
})

test_that("a real symbolic link stops the manifest where the system allows one", {
  dir <- make_project()
  made <- suppressWarnings(
    file.symlink(file.path(dir, "README.md"), file.path(dir, "notes.txt"))
  )
  skip_if_not(isTRUE(made), "this system will not make symbolic links")
  expect_error(apply_template_manifest(dir, no_rules(), "p"), "symbolic link")
})

test_that("links are found on Windows, where Sys.readlink reports none", {
  skip_if_not(.Platform$OS.type == "windows", "Windows only")
  dir <- make_project()
  made <- system2(
    "cmd",
    c(
      "/c",
      "mklink",
      "/J",
      shQuote(normalizePath(file.path(dir, "jump"), mustWork = FALSE)),
      shQuote(normalizePath(file.path(dir, "a")))
    ),
    stdout = FALSE,
    stderr = FALSE
  )
  skip_if_not(identical(made, 0L), "this system will not make junctions")
  expect_true("jump" %in% find_symlinks(dir))
  expect_error(refuse_symlinks(dir), "symbolic link")
  expect_false("a" %in% find_symlinks(dir))
})

test_that("template.yml cannot run R code", {
  withr::local_options(yaml.eval.expr = TRUE)
  withr::local_envvar(EGIT_EVAL_TEST = "")
  dir <- withr::local_tempdir()
  writeLines(
    "skip: !expr Sys.setenv(EGIT_EVAL_TEST = \"ran\")",
    file.path(dir, "template.yml")
  )
  try(read_template_manifest(dir), silent = TRUE)
  expect_equal(Sys.getenv("EGIT_EVAL_TEST"), "")
})

test_that("replace paths can use {{name}} after a rename", {
  dir <- make_project()
  write_file(dir, "R/x.R", "x <- 1")
  m <- no_rules(
    rename = c("R/x.R" = "R/{{name}}.R"),
    replace = list(
      "R/{{name}}.R" = list(list(find = "x <- 1", with = "{{name}} <- 1"))
    )
  )
  apply_template_manifest(dir, m, "proj")
  expect_equal(readLines(file.path(dir, "R/proj.R")), "proj <- 1")
})

test_that("skip removes whole folders and warns about a pattern that matches nothing", {
  dir <- make_project()
  write_file(dir, "data/raw/a.csv", "x")
  write_file(dir, "docs/a/b.md", "x")
  write_file(dir, "keep/x.txt", "x")
  apply_template_manifest(dir, no_rules(skip = c("data/", "docs/**")), "p")
  expect_false(dir.exists(file.path(dir, "data")))
  expect_false(dir.exists(file.path(dir, "docs")))
  expect_true(file.exists(file.path(dir, "keep/x.txt")))
  expect_warning(
    apply_template_manifest(dir, no_rules(skip = "nothing/here"), "p"),
    "nothing/here"
  )
})

test_that("skip and tidying never touch .git", {
  dir <- make_project()
  dir.create(file.path(dir, ".git/refs/tags"), recursive = TRUE)
  writeLines("[core]", file.path(dir, ".git/config"))
  suppressWarnings(apply_template_manifest(
    dir,
    no_rules(skip = "**/config"),
    "p"
  ))
  expect_true(file.exists(file.path(dir, ".git/config")))
  expect_true(dir.exists(file.path(dir, ".git/refs/tags")))
})

test_that("a rename that cannot happen aborts instead of reporting success", {
  dir <- withr::local_tempdir()
  write_file(dir, "a.txt", "1")
  write_file(dir, "b.txt", "2")
  m <- no_rules(rename = c("a.txt" = "b.txt/c.txt"))
  expect_error(apply_template_manifest(dir, m, "p"), "Could not rename")
  expect_true(file.exists(file.path(dir, "a.txt")))
})

# No deferred minors ------------------------------------------------------------

test_that("a replace entry in the wrong shape gets a plain message, not an R error", {
  shapes <- c(
    "replace:\n  a.txt: just some text",
    "replace:\n  a.txt:\n    - plain",
    "replace:\n  a.txt:\n    - find: [a, b]\n      with: c",
    "replace: not a map"
  )
  for (yml in shapes) {
    dir <- withr::local_tempdir()
    writeLines(yml, file.path(dir, "template.yml"))
    expect_error(read_template_manifest(dir), "wrong shape")
  }
})

test_that("replace leaves a binary file alone and says so", {
  dir <- make_project()
  writeBin(as.raw(c(0x89, 0x50, 0x00, 0x61, 0x62)), file.path(dir, "logo.png"))
  m <- no_rules(
    replace = list("logo.png" = list(list(find = "ab", with = "xy")))
  )
  expect_warning(apply_template_manifest(dir, m, "p"), "binary")
  expect_equal(
    readBin(file.path(dir, "logo.png"), "raw", 5),
    as.raw(c(0x89, 0x50, 0x00, 0x61, 0x62))
  )
})

test_that("a skip written with the wrong capitals points at the real name", {
  dir <- make_project()
  write_file(dir, "data/a.csv", "x")
  expect_warning(
    apply_template_manifest(dir, no_rules(skip = "Data/"), "p"),
    "data"
  )
  expect_true(file.exists(file.path(dir, "data/a.csv")))
})

test_that("a rename written with the wrong capitals points at the real name", {
  skip_on_os(c("windows", "mac"))
  dir <- make_project()
  write_file(dir, "Notes.md", "x")
  expect_warning(
    apply_template_manifest(
      dir,
      no_rules(rename = c("notes.md" = "n.md")),
      "p"
    ),
    "Notes.md"
  )
})

test_that("the capitals hint names the real spelling and stays silent otherwise", {
  files <- c("Notes.md", "R/x.R")
  expect_match(case_hint(files, "notes.md"), "Notes.md", fixed = TRUE)
  expect_equal(case_hint(files, "other.md"), "")
})

test_that("a template.yml that is not a list of settings is refused", {
  dir <- withr::local_tempdir()
  write_manifest(dir, "just some words")
  expect_error(read_template_manifest(dir), "must be a list of settings")
  write_manifest(dir, c("- skip", "- rename"))
  expect_error(read_template_manifest(dir), "must be a list of settings")
})

test_that("a rename whose source is not there warns and carries on", {
  dir <- make_project()
  m <- no_rules(rename = c("nothing.txt" = "other.txt"))
  expect_warning(
    apply_template_manifest(dir, m, "p"),
    "renames.*nothing.txt.*which is not in the template"
  )
  expect_false(file.exists(file.path(dir, "other.txt")))
  expect_true(file.exists(file.path(dir, "README.md")))
})

test_that("a rename that would overwrite a file stops and leaves both alone", {
  dir <- withr::local_tempdir()
  write_file(dir, "a.txt", "from a")
  write_file(dir, "b.txt", "from b")
  m <- no_rules(rename = c("a.txt" = "b.txt"))
  expect_error(
    apply_template_manifest(dir, m, "p"),
    "would overwrite a file that is already there"
  )
  expect_equal(readLines(file.path(dir, "a.txt")), "from a")
  expect_equal(readLines(file.path(dir, "b.txt")), "from b")
})

test_that("a replace aimed at a file that is not there warns and names it", {
  dir <- make_project()
  m <- no_rules(
    replace = list("missing.R" = list(list(find = "a", with = "b")))
  )
  expect_warning(
    apply_template_manifest(dir, m, "p"),
    "missing.R.*which is not in the project"
  )
})
