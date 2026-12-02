# Contributing to easygit

Thank you for considering a contribution to easygit. The package exists
so that an R user can do routine version control, and work with GitHub
or GitLab, without opening a terminal. Changes are held to a high bar
for safety: people run these commands against repositories that hold
their only copy of some work.

This guide is short on purpose. If something here is unclear, open an
issue and ask.

## Never post credentials

easygit signs in to GitHub and GitLab. **Do not paste access tokens,
passwords, SSH private keys, or the contents of `.Renviron`, `.netrc`,
or a credential helper into an issue, pull request, or discussion.**
That includes screenshots and copied console output. Replace internal
server names and project paths with placeholders such as
`git.example.com` and `group/project` when they are private.

If you accidentally post a secret, revoke it at the provider first, then
tell the maintainer (see
[SECURITY.md](https://andrew-farrey.github.io/easygit/SECURITY.md)) so
the post can be removed.

## Reporting a bug or suggesting a feature

Please use the issue forms. The most useful reports include:

- a minimal reproducible example.
  [`git.sandbox()`](https://andrew-farrey.github.io/easygit/reference/git.sandbox.md)
  builds a throwaway repository for this, and the
  [reprex](https://reprex.tidyverse.org/) package helps,
- the provider (GitHub, GitLab.com, a self-hosted GitLab, GitHub
  Enterprise),
- the output of
  [`sessionInfo()`](https://rdrr.io/r/utils/sessionInfo.html), including
  the easygit version.

If a command behaves differently on your server (an older GitLab, a
proxy, an unusual SSH setup), use the “Server or provider behavior”
form. Those reports are especially valuable because the package was
developed against a small number of servers.

For a non-trivial change, **open an issue before writing code** so we
can agree on the approach. It saves you from work that conflicts with
the design contract below.

## Design contract

These are the rules the package follows. A pull request that breaks one
is likely to be asked to change.

1.  **Safe by default.** Preview consequential operations, confirm
    destructive ones, and double-confirm the especially dangerous ones.
    Never silently overwrite history, discard changes, or resolve a
    conflict.
2.  **Local and remote are different, and the messages say which.** A
    commit is not a push. Console output must make clear what happened
    on the user’s computer and what reached a server.
3.  **Informative.** Print readable output with `cli`. Functions that
    report state return tibbles or other ordinary R objects, and are
    pipe-friendly. Functions that act return their result invisibly.
4.  **Errors explain themselves.** Use
    [`cli::cli_abort()`](https://cli.r-lib.org/reference/cli_abort.html)
    and say what went wrong and what to do next. A person who declines a
    question gets a plain “Canceled” note, through `cancel()`, not a
    stack trace.
5.  **Credentials stay out of sight.** Never print a token, put one in a
    project file, a URL, a log, or a commit, and never store one in
    plain text. Use `gitcreds`, the system credential manager, or an
    environment variable.
6.  **One vocabulary for both providers.** A GitHub pull request and a
    GitLab merge request are reached through the same function. Provider
    differences live in the provider layer, not in each command.
7.  **Names are discoverable.** Public functions start with `git.` and
    use `snake_case` after it. Add new ones to
    [`git.help()`](https://andrew-farrey.github.io/easygit/reference/git.help.md)
    and to `_pkgdown.yml`.
8.  **Prefer established packages.** Use `gert`, `gitcreds`, `httr2`,
    `cli`, and `processx` instead of reimplementing Git. Think twice
    before adding a dependency.

## Development setup

``` r

# install.packages(c("devtools", "testthat", "roxygen2", "lintr", "covr"))
devtools::load_all()     # load the package from source
devtools::test()         # run the test suite
devtools::document()     # regenerate man/ and NAMESPACE after editing roxygen
devtools::check()        # R CMD check; aim for 0 errors, 0 warnings, 0 notes
```

## Tests

Tests never touch the network or real credentials.

- Use synthetic repositories (`local_repo()`, `local_clone()`,
  `local_diverged()` in `tests/testthat/helper-repos.R`) rather than a
  real project.
- Mock provider responses with `mock_api()` (`helper-api.R`), and
  answers to questions with `local_answers()`.
- `tests/testthat/test-live.R` runs against a real server only when
  `EASYGIT_LIVE_HOST` is set, so it is skipped on CI and for everyone by
  default.
- A bug fix needs a test that fails without the fix.

## Pull request checklist

The change is described in `NEWS.md` (user-facing changes only).

New behavior has tests, and a bug fix has a test that fails without it.

Roxygen documentation is updated and `devtools::document()` has been
run.

New or changed commands appear in
[`git.help()`](https://andrew-farrey.github.io/easygit/reference/git.help.md)
and `_pkgdown.yml`.

`devtools::check()` passes, and `lintr::lint_package()` reports nothing.

No token, password, key, or private server name was added anywhere.

## Code style

- Follow the [tidyverse style guide](https://style.tidyverse.org/). The
  code is formatted with [Air](https://posit-dev.github.io/air/); run
  `air format .` if you have it.
- Use the native pipe `|>` and `\(x)` lambdas, and qualify external
  calls with `pkg::fn()`.
- Validate input once, at exported functions, and keep the code below it
  plain.
- Write prose in American English without em dashes; use commas, colons,
  or semicolons.
- Wrap code, argument, and function names in backticks in documentation.

## Code of conduct

Please note that this project is released with a [Contributor Code of
Conduct](https://andrew-farrey.github.io/easygit/CODE_OF_CONDUCT.md). By
contributing, you agree to abide by its terms.
