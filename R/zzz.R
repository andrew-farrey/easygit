.onAttach <- function(libname, pkgname) {
  if (isTRUE(getOption("easygit.quiet"))) {
    return(invisible())
  }
  version <- as.character(utils::packageVersion(pkgname))
  lines <- c(
    paste0("easygit ", version, ": version control from the R console."),
    "Try git.status(), git.commit(\"message\"), git.push(). Full list: git.help()"
  )

  # If we are inside a repository, say where we are. Local-only, so it is fast.
  where <- tryCatch(
    {
      root <- gert::git_find(".")
      info <- repo_info(root)
      n <- nrow(gert::git_status(repo = root))
      ab <- ahead_behind(root)
      bits <- c(
        paste0(
          "on branch ",
          if (is.na(info$branch)) "(no commits yet)" else info$branch
        ),
        if (n > 0) paste0(n, " uncommitted change", if (n != 1) "s"),
        if (!is.na(ab[["ahead"]]) && ab[["ahead"]] > 0) {
          paste0(
            ab[["ahead"]],
            " commit",
            if (ab[["ahead"]] != 1) "s",
            " not pushed"
          )
        }
      )
      paste0(
        "Repository ",
        basename(normalizePath(root, winslash = "/")),
        ": ",
        paste(bits, collapse = ", ")
      )
    },
    error = function(e) NULL
  )
  if (!is.null(where)) {
    lines <- c(lines, where)
  }
  lines <- c(
    lines,
    "(Loading from .Rprofile? Silence this with options(easygit.quiet = TRUE).)"
  )
  packageStartupMessage(paste(lines, collapse = "\n"))
}
