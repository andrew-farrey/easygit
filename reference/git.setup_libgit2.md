# Build libgit2 for the gert package, for servers that lack it

easygit does its Git work through the 'gert' package, and gert needs the
libgit2 library. On Windows and macOS gert brings its own. On Linux it
uses the one the system provides, so a gert installed as a ready-made
binary can fail to load with the message
`libgit2.so.1.7: cannot open shared object file: No such file or directory`.
That happens on shared servers such as Posit Workbench when the binary
was built on a system with a newer libgit2 than the server has. It can
happen even though `install.packages("gert")` appeared to succeed:
installing a binary only unpacks it, and the missing library is not
noticed until gert is first loaded.

## Usage

``` r
git.setup_libgit2(confirm = TRUE, dir = libgit2_dir())
```

## Arguments

- confirm:

  Ask before downloading and building. Set `FALSE` only in scripts.

- dir:

  Where to install libgit2. The default is a `libgit2` folder inside
  `tools::R_user_dir("easygit", "data")`; use this to put it somewhere
  else, such as `"~/opt/libgit2-1.7.2"`.

## Value

Invisibly, the path of the library file, or `FALSE` if there was nothing
to do.

## Details

`git.setup_libgit2()` fixes that without administrator rights. It
downloads libgit2 (version 1.7.2, checked against its known commit),
compiles it, and installs it into R's per-user data folder for easygit
(`tools::R_user_dir("easygit", "data")`), which survives updates to
easygit and R packages. It then adds one line, `EASYGIT_LIBGIT2`, to
your `.Renviron` so every new R session loads that copy before gert
needs it. Nothing else on the system is changed.

It needs `git`, `cmake`, `make`, a C compiler and the OpenSSL
development files, and a connection to github.com. It says what is
missing before it does anything. Building takes a few minutes. If
libssh2 is installed, SSH remotes work through gert; if not, libgit2 is
built without SSH and only HTTPS remotes work through gert.

Run it once, from R, on the server. It does nothing on Windows or macOS,
and nothing if gert already loads.

## Examples

``` r
if (FALSE) { # \dontrun{
git.setup_libgit2()
} # }
```
