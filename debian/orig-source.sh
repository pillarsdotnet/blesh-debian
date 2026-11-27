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

stamp="${1:?usage: $0 <date>+<commit>, e.g. 20261031+fb1811e}"
here="$(cd "$(dirname "$0")" && pwd)"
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
