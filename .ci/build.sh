#!/usr/bin/env bash
# Builds Caddy with the Sablier plugin as one static x86_64 Linux binary from the module files of this repository (main.go, go.mod and
# go.sum pin Caddy and the plugin and everything below them; Go checks every module against go.sum). Usage: build.sh <output file>.
# The tags drop the optional Badger, MySQL and PostgreSQL storage backends, as the Nix package did that this build replaces.
set -euo pipefail
out=${1:?usage: build.sh <output file>}
root=$(git rev-parse --show-toplevel)
work=$(mktemp -d)
# Whatever lands read-only in the module cache is made writable before the removal.
trap 'chmod -R u+w "$work" 2>/dev/null; rm -rf "$work"' EXIT
mkdir "$work/src" "$work/fetch"
git -C "$root" archive HEAD | tar -x -C "$work/src"
cd "$work/src"
caddy_version=$(sed -n 's#^\tgithub.com/caddyserver/caddy/v2 v\(.*\)$#\1#p' go.mod)
[ -n "$caddy_version" ] || { echo "go.mod names no Caddy version" >&2; exit 1; }
# go.mod's toolchain line names the toolchain when present; else its go line, which must then be a full release
# (go1.26 is a language version, not a downloadable toolchain).
go_toolchain=$(sed -n 's#^toolchain go\([0-9][0-9.]*\)$#\1#p' go.mod)
go_version=${go_toolchain:-$(sed -n 's#^go \([0-9][0-9.]*\)$#\1#p' go.mod)}
[[ $go_version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "go.mod names no full Go release (toolchain goX.Y.Z, or go X.Y.Z): '$go_version'" >&2; exit 1; }
# The official Go toolchain of exactly that release builds, whatever go is on PATH. A distribution's toolchain may differ
# from upstream: Nixpkgs' patches the standard library to read /etc/services, /etc/protocols, mime.types and the zoneinfo
# from /nix/store paths, which the binary then carries. GOTOOLCHAIN=go<release> alone does not ensure that: when the go
# on PATH is that very release, Go runs it and fetches nothing (the runner's Nixpkgs go is go.mod's release). So the
# toolchain module is fetched here, checked against the Go checksum database, and its go runs.
# GOENV=off: a per-user go env file (go env -w, read through HOME) could switch the checksum database off for the
# toolchain and every module; only the defaults and what this script sets apply.
export GOENV=off GOPATH="$work/gopath" GOCACHE="$work/gocache" GOFLAGS=-modcacherw
host=$(GOTOOLCHAIN=local go env GOHOSTOS)-$(GOTOOLCHAIN=local go env GOHOSTARCH)
# Fetched outside the module, so go.mod and go.sum stay as committed.
goroot=$(cd "$work/fetch" && GOTOOLCHAIN=local go mod download -json "golang.org/toolchain@v0.0.1-go${go_version}.${host}" | sed -n 's#^\t"Dir": "\(.*\)",$#\1#p')
[ -d "$goroot/bin" ] || { echo "the Go toolchain go${go_version} for ${host} was not fetched" >&2; exit 1; }
# A module zip carries no file modes; Go's own toolchain switch makes the commands executable the same way.
chmod u+x "$goroot"/bin/* "$goroot"/pkg/tool/*/*
export PATH="$goroot/bin:$PATH" GOTOOLCHAIN=local
unset GOROOT
running=$(go env GOVERSION)
[ "$running" = "go${go_version}" ] && [ "$(go env GOROOT)" = "$goroot" ] || { echo "the fetched toolchain does not run: $running from $(go env GOROOT)" >&2; exit 1; }
export CGO_ENABLED=0 GOOS=linux GOARCH=amd64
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
