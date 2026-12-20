#!/usr/bin/env bash
# Builds Caddy with the Sablier plugin as one static x86_64 Linux binary from the module files of this repository (main.go, go.mod and
# go.sum pin Caddy and the plugin and everything below them; Go checks every module against go.sum). Usage: build.sh <output file>.
# The tags drop the optional Badger, MySQL and PostgreSQL storage backends, as the Nix package did that this build replaces.
set -euo pipefail
out=${1:?usage: build.sh <output file>}
root=$(git rev-parse --show-toplevel)
work=$(mktemp -d)
# The toolchain Go fetches into the module cache is read-only (GOFLAGS=-modcacherw covers modules only).
trap 'chmod -R u+w "$work" 2>/dev/null; rm -rf "$work"' EXIT
git -C "$root" archive HEAD | tar -x -C "$work"
cd "$work"
caddy_version=$(sed -n 's#^\tgithub.com/caddyserver/caddy/v2 v\(.*\)$#\1#p' go.mod)
[ -n "$caddy_version" ] || { echo "go.mod names no Caddy version" >&2; exit 1; }
# go.mod's toolchain line names the toolchain when present; else its go line, which must then be a full release
# (go1.26 is a language version, not a downloadable toolchain).
go_toolchain=$(sed -n 's#^toolchain go\([0-9][0-9.]*\)$#\1#p' go.mod)
go_version=${go_toolchain:-$(sed -n 's#^go \([0-9][0-9.]*\)$#\1#p' go.mod)}
[[ $go_version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "go.mod names no full Go release (toolchain goX.Y.Z, or go X.Y.Z): '$go_version'" >&2; exit 1; }
# The official Go toolchain of exactly that release builds, whatever go is on PATH: Go fetches it itself (checked against
# the Go checksum database). A distribution's toolchain may differ from upstream; Nixpkgs' patches the standard library to
# read /etc/services, /etc/protocols, mime.types and the zoneinfo from /nix/store paths, which the binary then carries.
export GOTOOLCHAIN="go${go_version}"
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
