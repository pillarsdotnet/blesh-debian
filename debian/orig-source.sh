#!/bin/bash
# Fetch upstream's dated nightly tarball, verify it, and put it where
# dpkg-buildpackage expects the orig tarball.
#
# THERE IS NO RELEASE TO PACKAGE. Upstream's newest tag is 0.4.0-devel3, from
# April 2023; everything since has been on the main branch, published as dated
# nightly tarballs attached to a single GitHub release tagged "nightly". So a
# version of this package names a COMMIT, not a release, and the version string
# uses the "~git" form so that it sorts before the 0.4.0 that has not happened
# yet.
#
# ON THE CHECKSUMS: upstream publishes none - no sums file, no signature. So
# this writes down what it fetched on a first fetch and checks against that
# afterwards, which catches a truncated download or a re-uploaded asset and
# nothing more. Weaker than ruff or uv, and much weaker than yt-dlp, whose sums
# are GPG-signed. It is what is available here.
#
# DO NOT USE "ble-nightly.tar.xz". That asset is a moving pointer to the latest
# build: packaging it would make the version meaningless and the result
# unreproducible. Always the dated one.
set -euo pipefail

stamp="${1:?usage: $0 <date>+<commit> or <debian-upstream-version>}"
here="$(cd "$(dirname "$0")" && pwd)"

# EITHER FORM OF THE ARGUMENT IS ACCEPTED, and the second one is why: every
# other orig-source.sh in this estate takes the Debian upstream version
# straight out of debian/changelog, so that is what an automated build hands to
# this one. This script alone wanted the upstream STAMP instead, and the
# mismatch turned a release that was present and correct into
#
#   fetching ble-nightly-0.4.0~git20261031.fb1811e.tar.xz
#   curl: (22) The requested URL returned error: 404
#
# which reads exactly like upstream having deleted the nightly. It had not.
#
#   20261031+fb1811e              the upstream asset's stamp
#   0.4.0~git20261031.fb1811e     the same thing as a Debian version
case "$stamp" in
    *'~git'*)
        rest="${stamp#*\~git}"
        stamp="${rest%%.*}+${rest#*.}"
        echo "read the Debian version as stamp $stamp" >&2
        ;;
esac

# And a shape check, so a mangled argument fails HERE with something readable
# rather than as a 404 from GitHub eight lines further down.
case "$stamp" in
    [0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]+[0-9a-f]*) ;;
    *)
        echo "REFUSING: '$1' is neither <date>+<commit> nor" >&2
        echo "0.4.0~git<date>.<commit>; nothing by that name is published." >&2
        exit 1
        ;;
esac

sums="$here/upstream/checksums"
target="ble-nightly-${stamp}.tar.xz"
# The "+" has to be percent-encoded in the URL or GitHub reads it as a space.
url="https://github.com/akinomyoga/ble.sh/releases/download/nightly/${target//+/%2B}"
# Debian version: 0.4.0~git<date>.<commit>
version="0.4.0~git${stamp%%+*}.${stamp##*+}"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

cd "$work"
echo "fetching $target" >&2
curl -fsSL -o "$target" "$url"

if [ -s "$sums" ] && grep -q " ${target}\$" "$sums"; then
    echo "verifying against $sums" >&2
    sha256sum --check --strict "$sums"
else
    echo "NO RECORDED SUM for $target - writing what was fetched" >&2
    sha256sum "$target" > "$sums"
    cat "$sums" >&2
fi

# The tarball unpacks into ble-nightly-<stamp>/, which dpkg-source strips as
# the single top-level directory.
cp "$target" "$here/../../ble.sh_${version}.orig.tar.xz"
echo "wrote ../ble.sh_${version}.orig.tar.xz" >&2
echo "remember: debian/changelog needs ${version}-1" >&2
