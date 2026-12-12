#!/usr/bin/env bash
# Builds Caddy with the Sablier plugin as one static x86_64 Linux binary from the module files of this repository (main.go, go.mod and
# go.sum pin Caddy and the plugin and everything below them; Go checks every module against go.sum). Usage: build.sh <output file>.
# The tags drop the optional Badger, MySQL and PostgreSQL storage backends, as the Nix package did that this build replaces.
set -euo pipefail
out=${1:?usage: build.sh <output file>}
root=$(git rev-parse --show-toplevel)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
git -C "$root" archive HEAD | tar -x -C "$work"
cd "$work"
caddy_version=$(sed -n 's#^\tgithub.com/caddyserver/caddy/v2 v\(.*\)$#\1#p' go.mod)
[ -n "$caddy_version" ] || { echo "go.mod names no Caddy version" >&2; exit 1; }
export GOPATH="$work/gopath" GOCACHE="$work/gocache" GOFLAGS=-modcacherw CGO_ENABLED=0 GOOS=linux GOARCH=amd64
go build -mod=readonly -trimpath -buildvcs=false -tags nobadger,nomysql,nopgx \
  -ldflags "-s -w -X github.com/caddyserver/caddy/v2.CustomVersion=${caddy_version}" -o "$out" .
# The binary must be static, name the Caddy version it is, carry the plugin and no build path.
kind=$(file -b "$out")
grep -q 'statically linked' <<< "$kind" || { echo "caddy is not statically linked: $kind" >&2; exit 1; }
shown=$(env -i "$out" version)
grep -q "^${caddy_version} v${caddy_version}" <<< "$shown" || { echo "caddy version does not name ${caddy_version}: $shown" >&2; exit 1; }
modules=$(env -i "$out" list-modules)
grep -q 'sablier' <<< "$modules" || { echo "the Sablier plugin is not in the binary" >&2; exit 1; }
if grep -a -q -E "$work|/nix/store" "$out"; then echo "a build path is left in the binary" >&2; exit 1; fi
