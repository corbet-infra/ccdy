# ccdy

<!-- ccid:security:begin (rendered by ccid render; do not edit by hand) -->
**Security and dependencies:** watched by Renovate (with OSV vulnerability alerts); an update is merged only when its tests pass. See the [security policy](SECURITY.md).
<!-- ccid:security:end -->

Caddy with the Sablier plugin (`github.com/sablierapp/sablier-caddy-plugin`), built as one static Linux binary. It is the web front that
wakes an application on demand: the plugin asks Sablier to start the workload behind a route and shows a waiting page until it answers.

The repository holds no Caddy source. `main.go`, `go.mod` and `go.sum` pin Caddy and the plugin and every module below them; Go checks each
module against `go.sum`. To move to another Caddy or plugin version, change the two `require` lines of `go.mod`, run `go mod tidy`, and release.

## Releases

A release is one static x86_64 Linux binary, `caddy-sablier-v<version>-x86_64-unknown-linux-musl`, with a `SHA256SUMS` file, on the
forge's release page. It is built from the tagged commit by `.ci/release-build.sh`, only when one is dispatched, with the tags
`nobadger,nomysql,nopgx` (no Badger, MySQL or PostgreSQL storage backend) and without cgo. `caddy version` names the Caddy version.
The version of the release is the one in `package.json`; it does not follow Caddy's.

```
caddy-sablier-v0.1.0-x86_64-unknown-linux-musl version
caddy-sablier-v0.1.0-x86_64-unknown-linux-musl list-modules
```

## Build by hand

```
bash .ci/build.sh ./caddy      # needs Go; builds from the committed tree and checks the result
```
