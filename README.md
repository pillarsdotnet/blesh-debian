# blesh-debian

Independent Debian packaging for [ble.sh](https://github.com/akinomyoga/ble.sh),
a full-featured line editor for Bash.

**This one is a different shape from the rest of this estate's packaging.** It is
a _bash library_, not a program: no compiled artifact, no binary to verify,
nothing to strip. A shell sources `/usr/share/blesh/ble.sh` from its startup
file.

## There is no release to package

Upstream's newest tag is **0.4.0-devel3, from April 2023**. Development since
has been on the main branch, published as dated nightly tarballs attached to a
single GitHub release tagged `nightly`. So this packages a commit, not a
release, and the version says so:

```text
0.4.0~git20261031.fb1811e-1
```

The **tilde** matters. It sorts _before_ the unreleased 0.4.0, which is correct
for a pre-release snapshot — the Ubuntu archive uses the same form. The
third-party package this replaces used `0.4.0-git...` with a hyphen, which sorts
_after_ 0.4.0 and so claims to be newer than a release that has not happened.

`debian/orig-source.sh` also refuses to use `ble-nightly.tar.xz`, the moving
"latest" pointer — packaging that would make the version meaningless.

## The install path is an interface

This estate's shell startup sources `/usr/share/blesh/ble.sh` by absolute path,
from `roles/terminal/files/bashrc.d/0_ble.sh`, deferring the attach to
`zzz_ble_attach.sh` so the `atuin` hooks register first. Moving this tree would
break an interactive shell on every host, so the path matches both the package
it replaces and upstream's own installer.

## Testing a library that needs a terminal

**`bash -n` over every shipped file, mandatory.** For a repack of a shell
library this is the failure mode that matters: a truncated download leaves files
that look fine until a shell sources them, and the symptom is then a broken
login rather than a failed build. 308 files checked.

**A real load test, under a pseudo-terminal.** ble.sh refuses to run without
one — _"cannot find a controlling TTY/PTY in this session"_ — so the test uses
`script(1)` and feeds commands on its **stdin**. `bash -i -c` does not work:
`-c` makes the shell non-interactive whatever `-i` says, and ble.sh checks.

If no PTY can be allocated the load test **prints that it is skipping** and the
build continues, since a `chroot` without `/dev/pts` would otherwise make the
package impossible to build. The skip is in the build log, not silent.

## What is not installed

`cache.d/` and `run/` are empty directories in the tarball and are **omitted**:
ble.sh resolves its cache under `${XDG_CACHE_HOME:-$HOME/.cache}`, so
root-owned empty directories under `/usr/share` would be clutter at best and
misleading about where state lives at worst.

`lib/benchmark.ksh` **is** shipped, at upstream's own `0644`, with a `lintian`
override explaining why: it carries a shebang, nothing references it, and making
it executable would advertise a `ksh` script as runnable on hosts with no `ksh`.

## Building

```sh
./debian/orig-source.sh 20261031+fb1811e
dpkg-buildpackage -us -uc -b
```

The fetch script also takes the Debian upstream version, which is what the
build check in `.forgejo/` hands it:

```sh
./debian/orig-source.sh 0.4.0~git20261031.fb1811e
```

Both name the same nightly. Anything that is neither shape is refused up front,
rather than becoming a 404 that looks like a withdrawn release.
