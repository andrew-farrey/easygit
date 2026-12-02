# Security policy

## Reporting a security problem

easygit handles credentials: it signs in to GitHub and GitLab, reads and
writes tokens through the system credential manager, and sends them to
the servers you name. If you believe you have found a vulnerability, for
example a way a token could be printed, logged, stored in plain text,
sent to the wrong host, or a command that could run untrusted input,
please report it privately.

- Use GitHub’s “Report a vulnerability” button on the [Security
  tab](https://github.com/andrew-farrey/easygit/security), or
- email the maintainer at the address in the `DESCRIPTION` file.

Please do not open a public issue for a vulnerability. You can expect an
acknowledgment within a few days.

## Accidentally posted a secret

If you pasted an access token, password, or private key into an issue,
pull request, or comment (including in a screenshot or copied console
output):

1.  **Revoke it at the provider now**, before anything else. Treat it as
    compromised even if you delete the post, because the text may
    already be cached or copied.
2.  Tell the maintainer by one of the private routes above so any copies
    can be removed.

[`git.auth_status()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
shows where easygit found a credential without printing it, so it is
safe to paste.

## Supported versions

Fixes are made to the current release only.
