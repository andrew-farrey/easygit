## What this changes and why

<!-- Link the issue this addresses (e.g. "Fixes #12"). For a non-trivial change,
please open an issue first; see CONTRIBUTING.md. -->

## Does it change what an existing command does?

<!-- For valid input, does any command now return or print something different
from before (values, columns, messages, prompts), or ask fewer questions before
acting? If yes, describe exactly what changes and why. If no, say "No change to
existing behavior". -->

## Is anything more dangerous?

<!-- Does this add or change a command that discards changes, rewrites history,
force pushes, deletes a branch, or handles a credential? Say how it previews and
confirms before acting. If not, say "No". -->

## Checklist

- [ ] Described in `NEWS.md` (user-facing changes only)
- [ ] Tests added; a bug fix has a test that fails without it
- [ ] Roxygen updated and `devtools::document()` run
- [ ] New or changed commands are in `git.help()` and `_pkgdown.yml`
- [ ] `devtools::check()` passes with 0 errors, 0 warnings, 0 notes
- [ ] `lintr::lint_package()` is clean
- [ ] No token, password, key, or private server name added anywhere
