# Getting help with easygit

## Where to start

- **Documentation:** <https://andrew-farrey.github.io/easygit/> has a reference
  page for every command and guides that walk through routine work, signing in,
  undoing mistakes, and GitLab and GitHub. In R, `git.help()` prints the whole
  vocabulary and `vignette("easygit", package = "easygit")` is the beginner's
  guide.
- **Something looks wrong:** open an issue with the
  [bug report form](https://github.com/andrew-farrey/easygit/issues/new/choose).
- **Your server behaves differently:** use the "Server or provider behavior"
  form in the same place.

## Before you post

easygit works with credentials. **Do not post access tokens, passwords, or private
keys**, and replace private server names and project paths with placeholders.
`git.auth_status()` and `git.sitrep()` are safe to paste: they do not print
secrets.

A good report is a minimal reproducible example. `git.sandbox()` makes a
throwaway repository, and the [reprex](https://reprex.tidyverse.org/) package
turns your code and output into something easy to paste.

## What this project does not cover

easygit is a front end to Git and to the GitHub and GitLab APIs. Questions about
how Git itself works, about your organization's server, accounts, or access
tokens, or about the providers' own features are best directed to your server
administrator or the provider's documentation.
