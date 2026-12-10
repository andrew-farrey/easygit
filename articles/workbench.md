# Using easygit on Posit Workbench and other Linux servers

A shared server such as Posit Workbench has no desktop, no credential
manager and often no administrator you can reach quickly. easygit is
built to work there without a terminal. This guide covers the two things
that differ from a laptop: getting the `gert` package to load, and
signing in.

## Install

If you do not have the pak package yet, run `install.packages("pak")`
first.

``` r

pak::pak("andrew-farrey/easygit")
```

easygit needs the `gert` package, version 2.4.0 or newer, and the `git`
program. Most servers have both. Check with:

``` r

system("git --version")
```

## If the gert package will not load

Loading easygit on a server may print this instead of the usual
greeting:

    easygit 0.1.0: version control from the R console.
    easygit cannot work yet: the gert package would not load.
      unable to load shared object '.../gert/libs/gert.so':
        libgit2.so.1.7: cannot open shared object file: No such file or directory

The installation of `gert` itself looked fine, and that is what makes
this confusing. Installing a binary only unpacks files, so
`install.packages("gert")` reports success. The missing system library
is not noticed until `gert` is first loaded, which is when easygit
loads.

**What it means.** `gert` does its Git work through a C library called
libgit2. Windows and macOS builds of `gert` carry their own copy. On
Linux, `gert` uses the one installed on the system. Package Manager
serves ready-made Linux binaries, and a binary built for a system with a
newer libgit2 than your server’s will not load. Reinstalling the same
binary does not help.

**The fix, without an administrator.**
[`git.setup_libgit2()`](https://andrew-farrey.github.io/easygit/reference/git.setup_libgit2.md)
builds the library into a folder you own:

``` r

git.setup_libgit2()
```

It asks first, then:

1.  downloads libgit2 1.7.2 from GitHub, and refuses to continue unless
    the download is exactly the release easygit expects;
2.  compiles it, which took about 15 seconds with four build jobs in
    testing (use `options(Ncpus = 4)` to speed it up, and allow a few
    minutes on a busy server);
3.  installs it in R’s per-user data folder for easygit
    (`tools::R_user_dir("easygit", "data")`), which is outside the R
    library and survives package updates, or in `dir =` if you choose
    another place such as `~/opt/libgit2-1.7.2`;
4.  loads it, checks that `gert` now works, and only then adds one line,
    `EASYGIT_LIBGIT2`, to your `.Renviron`.

From then on, easygit loads that copy each time it starts, before `gert`
needs it. Nothing else on the server changes, and other users are not
affected.

**What it needs.** `git`, `cmake`, `make`, a C compiler and the OpenSSL
development files, plus a connection to github.com. It lists anything
missing before it starts, so you can pass the list to your
administrator. To look yourself:

``` r

Sys.which(c("git", "cmake", "make", "cc", "gcc"))
file.exists("/usr/include/openssl/ssl.h")
```

**SSH remotes.** If the libssh2 development files are present, libgit2
is built with SSH support. If not, it is built without, and `gert` can
use HTTPS remotes only (the function says which). HTTPS with a token is
the simpler choice on a shared server anyway; see below.

**Using a different folder.** The default folder is found automatically.
If you pass `dir =`, easygit finds it through the `.Renviron` line
instead. R reads a project’s own `.Renviron` in place of your user-level
one, so in a project that has one, add the `EASYGIT_LIBGIT2` line to
that file too.
[`git.setup_libgit2()`](https://andrew-farrey.github.io/easygit/reference/git.setup_libgit2.md)
warns when it sees this.

**Taking it back out.** Delete the `EASYGIT_LIBGIT2` line from your
`.Renviron` and remove the folder:

``` r

unlink(tools::R_user_dir("easygit", "data"), recursive = TRUE)
```

If your administrator later installs a suitable libgit2 system-wide, you
do not need the copy any more.

**If `gert` loads but is too old.** easygit warns at load when `gert` is
older than 2.4.0 and some commands would fail. Update it with
`install.packages("gert")`.

## Signing in

A server usually has no place to keep a token.
[`git.auth()`](https://andrew-farrey.github.io/easygit/reference/git.auth.md)
offers to keep it in memory for eight hours or in a file in your home
folder, explains the trade-off of each, and points to environment
variables and SSH if you want neither. Tokens are never printed. The
whole story, including SSH keys and what to ask your Workbench
administrator, is in
[`vignette("authentication")`](https://andrew-farrey.github.io/easygit/articles/authentication.md).

``` r

git.auth_check()   # what is set up? changes nothing
git.auth()         # fixes only what is missing
```

## Loading easygit from `.Rprofile`

easygit prints a short message when it loads, including where you are if
the working directory is a repository, so a startup file is never
silent. Silence it with `options(easygit.quiet = TRUE)`.

## Where to next

- [`vignette("easygit")`](https://andrew-farrey.github.io/easygit/articles/easygit.md):
  a beginner’s guide
- [`vignette("workflow")`](https://andrew-farrey.github.io/easygit/articles/workflow.md):
  a typical workflow, start to finish
- [`vignette("authentication")`](https://andrew-farrey.github.io/easygit/articles/authentication.md):
  tokens, SSH keys and Workbench’s managed credentials
