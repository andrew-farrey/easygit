## Submission

This is a new submission (version 0.1.0).

## Test environments

* Local: Windows 11, R 4.6.1
* win-builder: R release
* R-hub (GitHub Actions): Linux R-devel, Ubuntu R release, Windows R-devel,
  macOS (arm64) R-devel, and the `donttest` and `nosuggests` configurations

## R CMD check results

0 errors | 0 warnings | 1 note

* This is a new submission.

The R-hub `nosuggests` configuration reports one error: re-building the
vignettes needs 'rmarkdown', which is a suggested package (the vignette
builder) and is installed on CRAN's check machines. Examples and tests pass in
that configuration.

## Notes for the reviewer

* The package runs the `git` program and talks to GitHub and GitLab servers, so
  examples that need a signed-in account or a server are wrapped in `\dontrun{}`.
  Every other example builds a throwaway repository with `git.sandbox()` in the
  session's temporary directory.
* Tests never use the network, the user's Git configuration or `~/.Renviron`.
  They use temporary repositories and recorded server responses.
* No published references describe the methods in this package; it wraps
  existing tools ('gert', 'gitcreds', 'httr2') with a console-friendly interface.
