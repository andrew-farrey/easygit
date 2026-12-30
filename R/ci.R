#' Inspect CI/CD pipelines from R (GitLab CI and GitHub Actions)
#'
#' One vocabulary for both providers. easygit works out which one you use from
#' the repository's remote, so the same commands work on gitlab.com, a
#' self-hosted GitLab, github.com and GitHub Enterprise. Everything returns
#' tibbles you can analyze; provider-specific detail is preserved in the `raw`
#' list-column.
#'
#' * `git.ci.status()` shows the latest pipeline (GitLab) or workflow run
#'   (GitHub) for your branch, and which jobs failed.
#' * `git.ci.history()` lists recent pipelines/runs.
#' * `git.ci.jobs()` lists the jobs of one pipeline/run.
#' * `git.ci.logs()` reads a job's log.
#' * `git.ci.errors()` pulls out the error lines from every failed job, so you
#'   do not have to scroll through logs.
#' * `git.ci.tests()` lists test results. A *test report* is the list of each
#'   test and whether it passed, which GitLab builds from the JUnit files a job
#'   declares under `artifacts: reports: junit`. GitHub has no such report, so
#'   there it returns the *annotations* (problems a job pinned to a line of a
#'   file) instead: failures and warnings only, not passing tests.
#' * `git.ci.artifacts()` lists, and optionally downloads, build artifacts.
#'
#' A GitLab job can start another pipeline, called a *child* or *downstream*
#' pipeline. Its jobs are included, named `"trigger-job: job"`. GitHub runs one
#' *workflow run* per workflow file, so the latest commit can have several:
#' these functions look at all of them.
#'
#' You must be signed in: see [git.auth()]. The token needs the `api` scope on
#' GitLab, or `repo` and `workflow` on GitHub.
#'
#' @section Statuses:
#' Provider statuses are normalized to `"success"`, `"failed"`, `"running"`,
#' `"pending"`, `"canceled"`, `"skipped"`, `"manual"` or `"other"`. The
#' provider's own value is kept in `raw_status`.
#'
#' @param branch Branch to look at. `NULL` means the branch you are on.
#' @param run A pipeline / run id (see [git.ci.history()]). `NULL` means the
#'   latest one on `branch`.
#' @param n How many to list.
#' @param status Only pipelines with this (normalized) status, for example
#'   `"failed"`.
#' @param job A job id or job name. `NULL` picks the first failed job, or the
#'   last job if none failed.
#' @param tail Show only the last this-many lines of a log. `NULL` shows all.
#' @param max_lines Maximum error lines to keep per failed job.
#' @param to Folder to download artifacts into. `NULL` just lists them.
#' @param repo Path to the repository.
#' @param remote Remote name, or a project address such as
#'   `"https://git.mycompany.com/team/project"`, to inspect a project you have
#'   not cloned.
#'
#' @return Tibbles, as described for each function. `git.ci.status()` returns
#'   a one-row tibble for the latest run with its jobs in the `jobs`
#'   attribute. A project with no pipelines yet is not an error: the functions
#'   say so, and return an empty result (`git.ci.history()`, `git.ci.errors()`)
#'   or `NULL` invisibly (`git.ci.status()`, `git.ci.jobs()`, `git.ci.logs()`,
#'   `git.ci.artifacts()`). `git.ci.retry()` and `git.ci.cancel()` still stop
#'   with an error, since they cannot act on nothing.
#' @family CI/CD
#' @name git.ci
#' @examples
#' \dontrun{
#' git.ci.status()          # how is my branch doing?
#' git.ci.errors()          # why did it fail?
#' git.ci.history(n = 10)
#' git.ci.jobs()
#' git.ci.logs()            # log of the first failed job
#' git.ci.artifacts(to = "artifacts")
#'
#' # A project you have not cloned (e.g. internal GitLab)
#' git.ci.status(remote = "https://git.mycompany.com/team/project")
#' }
NULL

#' @rdname git.ci
#' @export
git.ci.history <- function(
  n = 20,
  branch = NULL,
  status = NULL,
  repo = ".",
  remote = NULL
) {
  ctx <- provider_context(repo, remote)
  branch <- branch %||% (if (is.na(ctx$branch)) NULL else ctx$branch)
  ci_history(ctx, n = n, branch = branch, status = status)
}

ci_history <- function(ctx, n = 20, branch = NULL, status = NULL) {
  if (!is.null(status)) {
    status <- rlang::arg_match(
      status,
      c(
        "success",
        "failed",
        "running",
        "pending",
        "canceled",
        "skipped",
        "manual"
      )
    )
  }
  if (ctx$provider == "gitlab") {
    items <- api_list(
      ctx,
      paste0("/projects/", ctx$project_id, "/pipelines"),
      query = list(
        ref = branch,
        status = status,
        order_by = "id",
        sort = "desc"
      ),
      n = n
    )
    raw_status <- pick_chr(items, "status")
    out <- tibble::tibble(
      id = pick_num(items, "id"),
      name = paste0("Pipeline #", pick_num(items, "iid")),
      status = norm_status("gitlab", raw_status),
      raw_status = raw_status,
      branch = pick_chr(items, "ref"),
      sha = short_id(pick_chr(items, "sha")),
      source = pick_chr(items, "source"),
      user = NA_character_,
      created = as_time(pick_chr(items, "created_at")),
      updated = as_time(pick_chr(items, "updated_at")),
      url = pick_chr(items, "web_url")
    )
  } else {
    gh_status <- if (is.null(status)) {
      NULL
    } else {
      switch(
        status,
        success = "success",
        failed = "failure",
        running = "in_progress",
        pending = "queued",
        canceled = "cancelled",
        skipped = "skipped",
        manual = "action_required"
      )
    }
    items <- api_list(
      ctx,
      paste0("/repos/", ctx$project_id, "/actions/runs"),
      query = list(branch = branch, status = gh_status),
      n = n,
      key = "workflow_runs"
    )
    raw_status <- ifelse(
      is.na(pick_chr(items, "conclusion")),
      pick_chr(items, "status"),
      pick_chr(items, "conclusion")
    )
    out <- tibble::tibble(
      id = pick_num(items, "id"),
      name = paste0(
        pick_chr(items, "name"),
        " #",
        pick_num(items, "run_number")
      ),
      status = norm_status(
        "github",
        pick_chr(items, "status"),
        pick_chr(items, "conclusion")
      ),
      raw_status = raw_status,
      branch = pick_chr(items, "head_branch"),
      sha = short_id(pick_chr(items, "head_sha")),
      source = pick_chr(items, "event"),
      user = pick_chr(items, "actor", "login"),
      created = as_time(pick_chr(items, "created_at")),
      updated = as_time(pick_chr(items, "updated_at")),
      url = pick_chr(items, "html_url")
    )
  }
  out$provider <- rep(ctx$provider, nrow(out))
  out$raw <- items
  structure(out, class = c("easygit_ci_history", class(out)))
}

#' @export
print.easygit_ci_history <- function(x, ...) {
  if (nrow(x) == 0) {
    cli::cat_line("No pipelines found.")
    return(invisible(x))
  }
  ago <- fmt_ago(x$created)
  sym <- status_symbol(x$status)
  for (i in seq_len(nrow(x))) {
    cli::cat_line(
      sym[i],
      " ",
      format(format(x$id[i], scientific = FALSE), width = 10),
      " ",
      format(x$status[i], width = 9),
      " ",
      format(x$branch[i], width = 18),
      " ",
      cli::col_yellow(x$sha[i]),
      "  ",
      cli::col_silver(ago[i])
    )
  }
  invisible(x)
}

# Find the pipeline/run to act on: an explicit id, or the latest on `branch`.
# A project with no pipelines is a normal state, not a failure, so the read-only
# commands say so and get NULL back (and return quietly). Commands that must act
# on a pipeline (retry, cancel) pass `strict = TRUE` and get an error instead.
ci_pick_run <- function(
  ctx,
  run,
  branch,
  strict = FALSE,
  call = rlang::caller_env()
) {
  if (!is.null(run)) {
    id <- format(run, scientific = FALSE)
    return(list(id = id, ids = id, row = NULL))
  }
  # GitHub starts one run per workflow, so one commit can have several
  github <- ctx$provider == "github"
  hist <- ci_history(ctx, n = if (github) 50 else 1, branch = branch)
  if (nrow(hist) == 0) {
    where <- if (is.null(branch)) "this project" else paste0("branch ", branch)
    hint <- if (ctx$provider == "gitlab") {
      "Does the project have a {.file .gitlab-ci.yml}, and has anything been pushed since?"
    } else {
      "Does the project have a workflow in {.file .github/workflows}, and has anything been pushed since?"
    }
    if (strict) {
      cli::cli_abort(
        c("No pipelines found for {where}.", "i" = hint),
        call = call
      )
    }
    cli::cli_inform(c("i" = "No pipelines found for {where}.", " " = hint))
    return(NULL)
  }
  if (github) {
    hist <- hist[hist$sha == hist$sha[1], , drop = FALSE]
    # the latest run of each workflow, the most troubled first
    hist <- hist[!duplicated(pick_chr(hist$raw, "name")), , drop = FALSE]
    urgency <- c(
      "failed",
      "running",
      "pending",
      "manual",
      "canceled",
      "other",
      "success",
      "skipped"
    )
    hist <- hist[order(match(hist$status, urgency)), , drop = FALSE]
  }
  ids <- format(hist$id, scientific = FALSE, trim = TRUE)
  list(id = ids[1], ids = ids, row = hist[1, ], runs = hist)
}

#' @rdname git.ci
#' @export
git.ci.status <- function(branch = NULL, repo = ".", remote = NULL) {
  ctx <- provider_context(repo, remote)
  branch <- branch %||% (if (is.na(ctx$branch)) NULL else ctx$branch)
  picked <- ci_pick_run(ctx, NULL, branch)
  if (is.null(picked)) {
    return(invisible(NULL))
  }
  jobs <- ci_jobs(ctx, picked$ids)
  row <- picked$row
  structure(
    row,
    class = c("easygit_ci_status", setdiff(class(row), "easygit_ci_history")),
    jobs = jobs,
    others = picked$runs[-1, , drop = FALSE]
  )
}

#' @export
print.easygit_ci_status <- function(x, ...) {
  jobs <- attr(x, "jobs")
  word <- if (x$provider == "gitlab") "Pipeline" else "Run"
  verdict <- switch(
    x$status,
    success = "passed",
    failed = "FAILED",
    running = "is running",
    pending = "is waiting",
    canceled = "was canceled",
    skipped = "was skipped",
    manual = "is waiting for a manual step",
    x$status
  )
  cli::cat_line(
    status_symbol(x$status),
    " ",
    cli::style_bold(paste0(
      word,
      " ",
      format(x$id, scientific = FALSE),
      " ",
      verdict
    )),
    " on ",
    x$branch,
    " (",
    cli::col_yellow(x$sha),
    ") ",
    cli::col_silver(fmt_ago(x$created))
  )
  if (!is.na(x$user)) {
    cli::cat_line("  triggered by ", x$user, " (", x$source, ")")
  }
  cli::cat_line("  ", cli::style_underline(x$url))
  others <- attr(x, "others")
  if (NROW(others)) {
    cli::cat_line(
      "  Also run for this commit: ",
      paste(
        status_symbol(others$status),
        pick_chr(others$raw, "name"),
        collapse = ", "
      )
    )
  }
  if (nrow(jobs)) {
    counts <- table(jobs$status)
    cli::cat_line(
      "  Jobs: ",
      paste(paste(counts, names(counts)), collapse = ", ")
    )
    bad <- jobs[jobs$status == "failed", , drop = FALSE]
    for (i in seq_len(nrow(bad))) {
      cli::cat_line(
        "  ",
        status_symbol("failed"),
        " ",
        bad$name[i],
        if (!is.na(bad$stage[i])) paste0(" (", bad$stage[i], ")"),
        if (isTRUE(bad$allow_failure[i])) cli::col_silver(" [allowed to fail]")
      )
    }
    if (nrow(bad)) {
      cli::cat_line(cli::format_inline(
        "  Why? {.code git.ci.errors()}   Full log: {.code git.ci.logs()}"
      ))
    }
  }
  invisible(x)
}

ci_jobs <- function(ctx, run_ids) {
  runs <- if (ctx$provider == "gitlab") {
    do.call(rbind, lapply(run_ids, \(id) gl_pipelines(ctx, id)))
  } else {
    data.frame(project = ctx$project_id, id = run_ids, via = NA_character_)
  }
  out <- do.call(
    rbind,
    Map(
      \(project, id, via) run_jobs(ctx, project, id, via),
      runs$project,
      runs$id,
      runs$via
    )
  )
  rownames(out) <- NULL
  structure(
    out,
    class = c("easygit_ci_jobs", setdiff(class(out), "easygit_ci_jobs"))
  )
}

# A GitLab pipeline and the child pipelines its trigger jobs started. `via` is
# the trigger job's name.
gl_pipelines <- function(
  ctx,
  id,
  project = ctx$project_id,
  via = NA,
  depth = 0
) {
  self <- data.frame(project = project, id = id, via = as.character(via))
  if (depth >= 3) {
    return(self)
  }
  bridges <- api_list(
    ctx,
    paste0("/projects/", project, "/pipelines/", id, "/bridges"),
    n = 100L
  )
  children <- lapply(bridges, function(b) {
    child <- pick(b, "downstream_pipeline", .default = NULL)
    if (is.null(child)) {
      return(NULL)
    }
    own <- format(pick(child, "project_id"), scientific = FALSE)
    gl_pipelines(
      ctx,
      format(pick(child, "id"), scientific = FALSE),
      project = if (identical(own, "NA")) project else own,
      via = pick(b, "name"),
      depth = depth + 1
    )
  })
  do.call(rbind, c(list(self), children))
}

run_jobs <- function(ctx, project, run_id, via) {
  if (ctx$provider == "gitlab") {
    items <- api_list(
      ctx,
      paste0("/projects/", project, "/pipelines/", run_id, "/jobs"),
      n = 200L
    )
    raw_status <- pick_chr(items, "status")
    out <- tibble::tibble(
      id = pick_num(items, "id"),
      name = if (is.na(via)) {
        pick_chr(items, "name")
      } else {
        paste0(via, ": ", pick_chr(items, "name"), recycle0 = TRUE)
      },
      stage = pick_chr(items, "stage"),
      status = norm_status("gitlab", raw_status),
      raw_status = raw_status,
      allow_failure = pick_lgl(items, "allow_failure"),
      started = as_time(pick_chr(items, "started_at")),
      finished = as_time(pick_chr(items, "finished_at")),
      duration = pick_num(items, "duration"),
      failed_step = NA_character_,
      url = pick_chr(items, "web_url")
    )
  } else {
    items <- api_list(
      ctx,
      paste0("/repos/", ctx$project_id, "/actions/runs/", run_id, "/jobs"),
      n = 200L,
      key = "jobs"
    )
    started <- as_time(pick_chr(items, "started_at"))
    finished <- as_time(pick_chr(items, "completed_at"))
    failed_step <- vapply(
      items,
      function(j) {
        steps <- pick(j, "steps", .default = list())
        bad <- Filter(
          function(s) identical(pick(s, "conclusion"), "failure"),
          steps
        )
        if (length(bad)) as.character(pick(bad[[1]], "name")) else NA_character_
      },
      character(1)
    )
    out <- tibble::tibble(
      id = pick_num(items, "id"),
      name = pick_chr(items, "name"),
      stage = NA_character_,
      status = norm_status(
        "github",
        pick_chr(items, "status"),
        pick_chr(items, "conclusion")
      ),
      raw_status = ifelse(
        is.na(pick_chr(items, "conclusion")),
        pick_chr(items, "status"),
        pick_chr(items, "conclusion")
      ),
      allow_failure = FALSE,
      started = started,
      finished = finished,
      duration = as.numeric(difftime(finished, started, units = "secs")),
      failed_step = failed_step,
      url = pick_chr(items, "html_url")
    )
  }
  out$run_id <- rep(as.numeric(run_id), nrow(out))
  out$project <- rep(project, nrow(out))
  out$provider <- rep(ctx$provider, nrow(out))
  out$raw <- items
  out
}

#' @rdname git.ci
#' @export
git.ci.jobs <- function(run = NULL, branch = NULL, repo = ".", remote = NULL) {
  ctx <- provider_context(repo, remote)
  branch <- branch %||% (if (is.na(ctx$branch)) NULL else ctx$branch)
  picked <- ci_pick_run(ctx, run, branch)
  if (is.null(picked)) {
    return(invisible(NULL))
  }
  ci_jobs(ctx, picked$ids)
}

#' @export
print.easygit_ci_jobs <- function(x, ...) {
  if (nrow(x) == 0) {
    cli::cat_line("No jobs.")
    return(invisible(x))
  }
  stages <- unique(x$stage)
  for (s in stages) {
    rows <- if (is.na(s)) {
      x[is.na(x$stage), , drop = FALSE]
    } else {
      x[!is.na(x$stage) & x$stage == s, , drop = FALSE]
    }
    if (!is.na(s)) {
      cli::cat_line(cli::style_bold(s))
    }
    sym <- status_symbol(rows$status)
    for (i in seq_len(nrow(rows))) {
      dur <- if (is.na(rows$duration[i])) {
        ""
      } else {
        cli::col_silver(paste0(" ", round(rows$duration[i]), "s"))
      }
      step <- if (!is.na(rows$failed_step[i])) {
        cli::col_red(paste0("  (failed at: ", rows$failed_step[i], ")"))
      } else {
        ""
      }
      cli::cat_line("  ", sym[i], " ", rows$name[i], dur, step)
    }
  }
  invisible(x)
}

# Strip terminal colors, GitLab section markers and GitHub timestamps.
clean_log <- function(text) {
  text <- gsub("\033\\[[0-9;?]*[ -/]*[@-~]", "", text)
  text <- gsub(
    "section_(start|end):[0-9]+:[A-Za-z0-9_.-]+(\\[[^]]*\\])?\r?",
    "",
    text
  )
  text <- gsub("\r\n", "\n", text, fixed = TRUE)
  lines <- strsplit(text, "\n", fixed = TRUE)[[1]]
  lines <- sub(
    paste0("^", intToUtf8(0xFEFF), "?[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:.]+Z "),
    "",
    lines
  )
  # a lone carriage return means "overwrite this line" (progress bars)
  vapply(
    strsplit(lines, "\r", fixed = TRUE),
    function(p) if (length(p)) p[length(p)] else "",
    character(1)
  )
}

# Choose the job to read: explicit id/name, else the first failed, else the last.
ci_pick_job <- function(jobs, job, call = rlang::caller_env()) {
  if (nrow(jobs) == 0) {
    cli::cli_abort("That pipeline has no jobs.", call = call)
  }
  if (!is.null(job)) {
    hit <- if (is.numeric(job) || grepl("^[0-9]+$", job)) {
      jobs$id == as.numeric(job)
    } else {
      jobs$name == job
    }
    if (!any(hit)) {
      cli::cli_abort(
        c(
          "No job {.val {job}} in this pipeline.",
          "i" = "Jobs: {.val {jobs$name}}"
        ),
        call = call
      )
    }
    return(jobs[which(hit)[1], ])
  }
  # Prefer a failure that actually broke the pipeline over an allowed one
  bad <- which(jobs$status == "failed" & !(jobs$allow_failure %in% TRUE))
  if (length(bad) == 0) {
    bad <- which(jobs$status == "failed")
  }
  if (length(bad)) jobs[bad[1], ] else jobs[nrow(jobs), ]
}

ci_job_log <- function(ctx, job_id, project) {
  endpoint <- if (ctx$provider == "gitlab") {
    paste0(
      "/projects/",
      project,
      "/jobs/",
      format(job_id, scientific = FALSE),
      "/trace"
    )
  } else {
    paste0(
      "/repos/",
      ctx$project_id,
      "/actions/jobs/",
      format(job_id, scientific = FALSE),
      "/logs"
    )
  }
  clean_log(api_call(ctx, endpoint, as = "text"))
}

#' @rdname git.ci
#' @export
git.ci.logs <- function(
  job = NULL,
  run = NULL,
  tail = 100,
  branch = NULL,
  repo = ".",
  remote = NULL
) {
  ctx <- provider_context(repo, remote)
  branch <- branch %||% (if (is.na(ctx$branch)) NULL else ctx$branch)
  picked <- ci_pick_run(ctx, run, branch)
  if (is.null(picked)) {
    return(invisible(NULL))
  }
  jobs <- ci_jobs(ctx, picked$ids)
  j <- ci_pick_job(jobs, job)
  lines <- ci_job_log(ctx, j$id, j$project)
  structure(
    lines,
    class = c("easygit_ci_log", "character"),
    job = j$name,
    status = j$status,
    url = j$url,
    tail = tail
  )
}

#' @export
print.easygit_ci_log <- function(x, ...) {
  lines <- unclass(x)
  attributes(lines) <- NULL
  tail <- attr(x, "tail")
  cli::cat_line(
    status_symbol(attr(x, "status")),
    " ",
    cli::style_bold(attr(x, "job")),
    " (",
    length(lines),
    " lines)  ",
    cli::style_underline(attr(x, "url"))
  )
  if (!is.null(tail) && length(lines) > tail) {
    cli::cat_line(cli::col_silver(paste0(
      "... ",
      length(lines) - tail,
      " earlier lines hidden (use tail = NULL for all)"
    )))
    lines <- utils::tail(lines, tail)
  }
  cli::cat_line(lines)
  invisible(x)
}

#' @rdname git.ci
#' @export
git.ci.errors <- function(
  run = NULL,
  max_lines = 15,
  branch = NULL,
  repo = ".",
  remote = NULL
) {
  ctx <- provider_context(repo, remote)
  branch <- branch %||% (if (is.na(ctx$branch)) NULL else ctx$branch)
  picked <- ci_pick_run(ctx, run, branch)
  empty <- tibble::tibble(
    job_id = numeric(),
    job = character(),
    stage = character(),
    line = integer(),
    text = character()
  )
  if (is.null(picked)) {
    return(invisible(structure(
      empty,
      class = c("easygit_ci_errors", class(empty))
    )))
  }
  jobs <- ci_jobs(ctx, picked$ids)
  failed <- jobs[jobs$status == "failed", , drop = FALSE]
  if (nrow(failed) == 0) {
    cli::cli_alert_success(
      "No failed jobs in {provider_name(ctx$provider)} run {picked$id}."
    )
    return(structure(empty, class = c("easygit_ci_errors", class(empty))))
  }
  rows <- lapply(seq_len(nrow(failed)), function(i) {
    lines <- ci_job_log(ctx, failed$id[i], failed$project[i])
    hit <- extract_error_lines(lines)
    if (length(hit) == 0) {
      hit <- utils::tail(seq_along(lines), 5)
    }
    hit <- utils::head(hit, max_lines)
    tibble::tibble(
      job_id = failed$id[i],
      job = failed$name[i],
      stage = failed$stage[i],
      line = hit,
      text = trimws(lines[hit])
    )
  })
  out <- do.call(rbind, rows)
  out <- out[nzchar(out$text), , drop = FALSE]
  structure(out, class = c("easygit_ci_errors", class(out)))
}

extract_error_lines <- function(lines) {
  pattern <- paste0(
    "Error|ERROR|FAILED|FAIL |Failure|fatal:|Fatal|Execution halted|Traceback|Exception|panic:|npm ERR|",
    intToUtf8(0x2716),
    "|",
    intToUtf8(0xD7),
    " "
  )
  benign <- "(^|[^0-9])0 (errors|failures|failed)|FAIL 0 |error_on|no errors|0 errors"
  which(grepl(pattern, lines) & !grepl(benign, lines))
}

#' @export
print.easygit_ci_errors <- function(x, ...) {
  if (nrow(x) == 0) {
    return(invisible(x))
  }
  for (job in unique(x$job)) {
    rows <- x[x$job == job, , drop = FALSE]
    cli::cat_line(
      status_symbol("failed"),
      " ",
      cli::style_bold(job),
      if (!is.na(rows$stage[1])) paste0(" (", rows$stage[1], ")")
    )
    cli::cat_line(paste0(
      "    ",
      cli::col_silver(format(rows$line, width = 5)),
      " ",
      rows$text
    ))
    cli::cat_line()
  }
  cli::cat_line(cli::format_inline(
    "Full log of a job: {.code git.ci.logs(job = \"<name>\")}"
  ))
  invisible(x)
}

#' @rdname git.ci
#' @export
git.ci.tests <- function(run = NULL, branch = NULL, repo = ".", remote = NULL) {
  ctx <- provider_context(repo, remote)
  branch <- branch %||% (if (is.na(ctx$branch)) NULL else ctx$branch)
  picked <- ci_pick_run(ctx, run, branch)
  empty <- tibble::tibble(
    suite = character(),
    name = character(),
    status = character(),
    duration = numeric(),
    file = character(),
    message = character()
  )
  rows <- if (is.null(picked)) {
    list()
  } else if (ctx$provider == "gitlab") {
    gl_test_rows(ctx, picked$ids)
  } else {
    gh_test_rows(ctx, picked$ids)
  }
  out <- do.call(rbind, c(list(empty), rows))
  structure(out, class = c("easygit_ci_tests", class(out)))
}

gl_test_rows <- function(ctx, ids) {
  runs <- do.call(rbind, lapply(ids, \(id) gl_pipelines(ctx, id)))
  suites <- unlist(
    Map(
      \(project, id) {
        api_call(
          ctx,
          paste0("/projects/", project, "/pipelines/", id, "/test_report")
        )$test_suites
      },
      runs$project,
      runs$id
    ),
    recursive = FALSE,
    use.names = FALSE
  )
  lapply(suites, function(s) {
    cases <- pick(s, "test_cases", .default = list())
    tibble::tibble(
      suite = rep(pick(s, "name", .default = NA_character_), length(cases)),
      name = pick_chr(cases, "name"),
      status = pick_chr(cases, "status"),
      duration = pick_num(cases, "execution_time"),
      file = pick_chr(cases, "file"),
      message = pick_chr(cases, "system_output")
    )
  })
}

gh_test_rows <- function(ctx, ids) {
  jobs <- ci_jobs(ctx, ids)
  lapply(seq_len(nrow(jobs)), function(i) {
    notes <- api_list(
      ctx,
      paste0(
        "/repos/",
        ctx$project_id,
        "/check-runs/",
        format(jobs$id[i], scientific = FALSE),
        "/annotations"
      ),
      n = if (jobs$status[i] == "failed") 100L else 30L
    )
    level <- pick_chr(notes, "annotation_level")
    keep <- level %in% c("failure", "warning")
    tibble::tibble(
      suite = rep(jobs$name[i], sum(keep)),
      name = pick_chr(notes[keep], "title"),
      status = ifelse(level[keep] == "failure", "failed", "warning"),
      duration = rep(NA_real_, sum(keep)),
      file = pick_chr(notes[keep], "path"),
      message = pick_chr(notes[keep], "message")
    )
  })
}

#' @export
print.easygit_ci_tests <- function(x, ...) {
  if (nrow(x) == 0) {
    cli::cat_line(
      "No test results. GitLab needs a JUnit report under artifacts: reports; GitHub reports only problems a job pinned to a file."
    )
    return(invisible(x))
  }
  counts <- table(x$status)
  cli::cat_line(paste(paste(counts, names(counts)), collapse = ", "))
  bad <- x[x$status %in% c("failed", "error", "warning"), , drop = FALSE]
  for (i in seq_len(nrow(bad))) {
    cli::cat_line(
      status_symbol(if (bad$status[i] == "warning") "other" else "failed"),
      " ",
      cli::style_bold(bad$name[i]),
      " (",
      bad$suite[i],
      ")",
      if (!is.na(bad$file[i])) cli::col_silver(paste0("  ", bad$file[i]))
    )
  }
  invisible(x)
}

#' @rdname git.ci
#' @export
git.ci.artifacts <- function(
  run = NULL,
  to = NULL,
  branch = NULL,
  repo = ".",
  remote = NULL
) {
  ctx <- provider_context(repo, remote)
  branch <- branch %||% (if (is.na(ctx$branch)) NULL else ctx$branch)
  picked <- ci_pick_run(ctx, run, branch)
  if (is.null(picked)) {
    return(invisible(NULL))
  }

  if (ctx$provider == "gitlab") {
    jobs <- ci_jobs(ctx, picked$ids)
    has <- vapply(
      jobs$raw,
      function(j) {
        !is.null(pick(j, "artifacts_file", "filename", .default = NULL))
      },
      logical(1)
    )
    sub <- jobs[has, , drop = FALSE]
    out <- tibble::tibble(
      id = sub$id,
      name = pick_chr(sub$raw, "artifacts_file", "filename"),
      job = sub$name,
      size = pick_num(sub$raw, "artifacts_file", "size"),
      expired = FALSE,
      expires = as_time(pick_chr(sub$raw, "artifacts_expire_at")),
      endpoint = paste0(
        "/projects/",
        sub$project,
        "/jobs/",
        format(sub$id, scientific = FALSE),
        "/artifacts"
      )
    )
    out$expired <- !is.na(out$expires) & out$expires < Sys.time()
    out$raw <- sub$raw
    out$run_id <- sub$run_id
  } else {
    found <- lapply(picked$ids, function(id) {
      api_list(
        ctx,
        paste0("/repos/", ctx$project_id, "/actions/runs/", id, "/artifacts"),
        n = 100L,
        key = "artifacts"
      )
    })
    items <- unlist(found, recursive = FALSE) %||% list()
    out <- tibble::tibble(
      id = pick_num(items, "id"),
      name = pick_chr(items, "name"),
      job = NA_character_,
      size = pick_num(items, "size_in_bytes"),
      expired = pick_lgl(items, "expired"),
      expires = as_time(pick_chr(items, "expires_at")),
      endpoint = paste0(
        "/repos/",
        ctx$project_id,
        "/actions/artifacts/",
        format(pick_num(items, "id"), scientific = FALSE),
        "/zip"
      )
    )
    out$raw <- items
    out$run_id <- rep(as.numeric(picked$ids), lengths(found))
  }

  if (!is.null(to)) {
    out$file <- NA_character_
    if (nrow(out) == 0) {
      cli::cli_alert_info("No artifacts to download.")
    } else {
      dir.create(to, recursive = TRUE, showWarnings = FALSE)
      for (i in which(!out$expired)) {
        label <- if (is.na(out$job[i])) {
          out$name[i]
        } else {
          paste0(out$job[i], "-", out$name[i])
        }
        file <- file.path(
          to,
          paste0(
            gsub("[^A-Za-z0-9._-]+", "_", label),
            if (!grepl("[.]zip$", label)) ".zip"
          )
        )
        if (file.exists(file)) {
          cli::cli_abort(c(
            "Refusing to overwrite {.file {file}}.",
            "i" = "Choose an empty folder with {.arg to}."
          ))
        }
        # Artifacts can be large, so allow far longer than for other requests
        resp <- api_call(
          ctx,
          out$endpoint[i],
          as = "response",
          timeout = 900
        )
        writeBin(httr2::resp_body_raw(resp), file)
        out$file[i] <- file
      }
      cli::cli_alert_success(
        "Downloaded {sum(!is.na(out$file))} artifact{?s} to {.path {to}}"
      )
      if (any(out$expired)) {
        cli::cli_alert_warning(
          "{sum(out$expired)} expired artifact{?s} could not be downloaded."
        )
      }
    }
  }
  structure(out, class = c("easygit_ci_artifacts", class(out)))
}

#' @export
print.easygit_ci_artifacts <- function(x, ...) {
  if (nrow(x) == 0) {
    cli::cat_line("No artifacts for this run.")
    return(invisible(x))
  }
  for (i in seq_len(nrow(x))) {
    mb <- if (is.na(x$size[i])) {
      "?"
    } else {
      format(round(x$size[i] / 1e6, 2), nsmall = 2)
    }
    cli::cat_line(
      "  ",
      x$name[i],
      if (!is.na(x$job[i])) paste0("  (job: ", x$job[i], ")"),
      "  ",
      mb,
      " MB",
      if (isTRUE(x$expired[i])) cli::col_red("  expired"),
      if ("file" %in% names(x) && !is.na(x$file[i])) {
        cli::col_green(paste0("  -> ", x$file[i]))
      }
    )
  }
  if (!"file" %in% names(x)) {
    cli::cat_line(cli::format_inline(
      "Download with {.code git.ci.artifacts(to = \"folder\")}"
    ))
  }
  invisible(x)
}

#' Start, retry or cancel a pipeline
#'
#' These change things on the server, and a pipeline may deploy or publish, so
#' each one asks for confirmation first (see `confirm`). In scripts they refuse
#' to run unless you pass `confirm = FALSE`.
#'
#' * `git.ci.run()` starts a new pipeline for a branch. On GitHub you must say
#'   which `workflow` (its file name, such as `"ci.yml"`) because only
#'   workflows with a `workflow_dispatch` trigger can be started manually.
#' * `git.ci.retry()` re-runs the failed jobs of a pipeline / run.
#' * `git.ci.cancel()` stops a running pipeline / run.
#'
#' @inheritParams git.ci
#' @param workflow GitHub only: workflow file name or id, e.g. `"ci.yml"`.
#' @param variables Optional named list or character vector of variables (GitLab
#'   CI variables, or GitHub workflow inputs), e.g. `c(ENV = "staging")`.
#' @param confirm Set to `FALSE` to skip the confirmation question (scripts).
#'
#' @return The pipeline/run id, invisibly (GitHub's dispatch returns none, so
#'   `NA` there).
#' @family CI/CD
#' @export
#' @examples
#' \dontrun{
#' git.ci.run()
#' git.ci.run("main", variables = c(DEPLOY = "false"))
#' git.ci.run(workflow = "ci.yml")     # GitHub
#' git.ci.retry()
#' git.ci.cancel()
#' }
git.ci.run <- function(
  branch = NULL,
  workflow = NULL,
  variables = NULL,
  confirm = TRUE,
  repo = ".",
  remote = NULL
) {
  ctx <- provider_context(repo, remote)
  branch <- branch %||% (if (is.na(ctx$branch)) NULL else ctx$branch)
  if (is.null(branch)) {
    cli::cli_abort(
      "Say which branch to run, e.g. {.code git.ci.run(\"main\")}."
    )
  }
  if (
    !is.null(variables) &&
      (is.null(names(variables)) || !all(nzchar(names(variables))))
  ) {
    cli::cli_abort(
      "{.arg variables} must be named, e.g. {.code c(ENV = \"staging\")}."
    )
  }
  if (ctx$provider == "github" && is.null(workflow)) {
    cli::cli_abort(c(
      "GitHub needs to know which workflow to start.",
      "i" = "Pass its file name, e.g. {.code git.ci.run(workflow = \"ci.yml\")}. It must have a {.code workflow_dispatch} trigger."
    ))
  }
  confirm_action(
    what = paste0(
      "start a new ",
      if (ctx$provider == "gitlab") "pipeline" else "workflow run",
      " on ",
      branch,
      " of ",
      ctx$path,
      " (it may deploy or publish if the project is set up that way)"
    ),
    confirm = confirm
  )
  vars <- if (is.null(variables)) NULL else as.list(variables)
  if (ctx$provider == "gitlab") {
    body <- list(ref = branch)
    if (!is.null(vars)) {
      body$variables <- unname(Map(
        function(k, v) list(key = k, value = as.character(v)),
        names(vars),
        vars
      ))
    }
    res <- api_call(
      ctx,
      paste0("/projects/", ctx$project_id, "/pipeline"),
      method = "POST",
      body = body
    )
    id <- pick(res, "id", .default = NA)
    cli::cli_alert_success(
      "Started pipeline {id} on {.field {branch}}: {.url {pick(res, 'web_url', .default = ctx$web)}}"
    )
  } else {
    body <- list(ref = branch)
    if (!is.null(vars)) {
      body$inputs <- lapply(vars, as.character)
    }
    api_call(
      ctx,
      paste0(
        "/repos/",
        ctx$project_id,
        "/actions/workflows/",
        workflow,
        "/dispatches"
      ),
      method = "POST",
      body = body
    )
    id <- NA
    cli::cli_alert_success(
      "Asked GitHub to run {.field {workflow}} on {.field {branch}}. It takes a few seconds to appear: check {.code git.ci.status()}."
    )
  }
  invisible(id)
}

#' @rdname git.ci.run
#' @export
git.ci.retry <- function(
  run = NULL,
  confirm = TRUE,
  branch = NULL,
  repo = ".",
  remote = NULL
) {
  ctx <- provider_context(repo, remote)
  branch <- branch %||% (if (is.na(ctx$branch)) NULL else ctx$branch)
  picked <- ci_pick_run(ctx, run, branch, strict = TRUE)
  confirm_action(
    what = paste0(
      "re-run the failed jobs of ",
      ctx$provider,
      " run ",
      picked$id,
      " in ",
      ctx$path
    ),
    confirm = confirm
  )
  endpoint <- if (ctx$provider == "gitlab") {
    paste0("/projects/", ctx$project_id, "/pipelines/", picked$id, "/retry")
  } else {
    paste0(
      "/repos/",
      ctx$project_id,
      "/actions/runs/",
      picked$id,
      "/rerun-failed-jobs"
    )
  }
  api_call(ctx, endpoint, method = "POST")
  cli::cli_alert_success(
    "Retrying the failed jobs of {picked$id}. Watch with {.code git.ci.status()}."
  )
  invisible(picked$id)
}

#' @rdname git.ci.run
#' @export
git.ci.cancel <- function(
  run = NULL,
  confirm = TRUE,
  branch = NULL,
  repo = ".",
  remote = NULL
) {
  ctx <- provider_context(repo, remote)
  branch <- branch %||% (if (is.na(ctx$branch)) NULL else ctx$branch)
  picked <- ci_pick_run(ctx, run, branch, strict = TRUE)
  going <- which(picked$runs$status %in% c("running", "pending"))
  if (length(going)) {
    picked$id <- picked$ids[going[1]]
  }
  confirm_action(
    what = paste0(
      "cancel ",
      ctx$provider,
      " run ",
      picked$id,
      " in ",
      ctx$path,
      " (jobs already running are stopped)"
    ),
    confirm = confirm
  )
  endpoint <- if (ctx$provider == "gitlab") {
    paste0("/projects/", ctx$project_id, "/pipelines/", picked$id, "/cancel")
  } else {
    paste0("/repos/", ctx$project_id, "/actions/runs/", picked$id, "/cancel")
  }
  api_call(ctx, endpoint, method = "POST")
  cli::cli_alert_success("Canceled {picked$id}.")
  invisible(picked$id)
}
