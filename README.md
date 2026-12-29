# fsend-web

`fsend-web` is a browser WebAssembly client for
[`polius/fsend`](https://github.com/polius/fsend) v1.24.1. It runs end-to-end
post-quantum CPaceOQUAKE pairing, QUIC transport over the HTTPS WebSocket
relay, and BLAKE3 verification inside a Web Worker.

## Architecture

- **`wasm/`** compiles `polius/fsend` v1.24.1 to `GOOS=js GOARCH=wasm`
  (`fsend.wasm`). It pairs over signaling HTTP endpoints and tunnels QUIC over
  the `/v1/sessions/{id}/ws` WebSocket relay.
- **`quirc_wasm/`** compiles `quirc` to a standalone WASI reactor
  (`quirc.wasm`) so desktop and mobile browsers without `BarcodeDetector` can
  scan QR codes locally from webcam frames.
- **`web/`** provides the static application, a Web Worker (`worker.js`), and
  a streaming POSIX virtual filesystem (`vfs.js`) backed by `Blob` slices for
  reads and the Origin Private File System (OPFS) for writes.
- **`patches/`** includes the two `polius/fsend` patches required for browser
  and QR interoperability:
  1. `fsend-web.patch` (`polius/fsend#358`) adds `GOOS=js GOARCH=wasm`
     WebSocket dial support and short-lived `ws_ticket` WebSocket subprotocol
     authentication for password-protected servers.
  2. `fsend-qr.patch` (`polius/fsend#357`) adds `--qr` terminal QR rendering
     and `https://` web share-link parsing to the `fsend` CLI.
- **`test/e2e.mjs`** runs during `nix build` and `nix flake check`. It verifies
  server-password gating, bidirectional file and text transfers between the
  WASM engine and `fsend` CLI, secondary transfer passphrases, and `quirc.wasm`
  normal and mirrored QR decoding.

## Build

Build the static web bundle (including pre-compressed `zstd`, `brotli`, and
`gzip` assets):

```bash
nix build github:johnrichardrinehart/fsend-web
```

Build the companion `fsend` CLI and relay server binary:

```bash
nix build github:johnrichardrinehart/fsend-web#fsend
```

To embed an Android App Links `/.well-known/assetlinks.json` document into the
static output, override `assetLinksJson`:

```nix
fsend-web.packages.${system}.fsend-web.override {
  assetLinksJson = builtins.toJSON [ ... ];
}
```

## Reverse Proxy Configuration

Serve the static `fsend-web` output at `/` and proxy `/v1/*`, `/health`,
`/healthz`, and `/readyz` to `fsend server` on the same origin. Browser clients
require a WebSocket-capable reverse proxy on `/v1/sessions/*/ws`.

## Verification

Format all tracked files and run all linters and end-to-end checks:

```bash
nix flake check --print-build-logs "git+file://$HOME/code/dev-worktrees/github.com/johnrichardrinehart/fsend-web/main"
```

## License

This project uses the Zero-Clause BSD license. See [`LICENSE`](LICENSE).
