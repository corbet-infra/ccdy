#!/usr/bin/env bash
# The file of a ccdy release, made by the release run (`ccid release build`): Caddy with the Sablier plugin as one static x86_64 Linux
# binary named caddy-sablier-v<version>-x86_64-unknown-linux-musl; see .ci/build.sh for how it is built and checked. The Go toolchain comes from the
# release job's runtime; go.mod names the version it needs and Go fetches that official toolchain itself (checked against the Go checksum database).
# The version and the output directory come from the release run; promotion adds SHA256SUMS.
set -euo pipefail
: "${CCID_RELEASE_DIR:?run by ccid release build}"
: "${CCID_RELEASE_VERSION:?run by ccid release build}"
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
bash "$here/build.sh" "$CCID_RELEASE_DIR/caddy-sablier-v${CCID_RELEASE_VERSION}-x86_64-unknown-linux-musl"
