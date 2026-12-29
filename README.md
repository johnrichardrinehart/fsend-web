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

### Android App Links (`assetLinksJson`)

`fsend-web` encodes share QR codes as `https://<host>/#code=<share-code>` URLs
instead of a custom `fsend://` URI. If a receiver does not have the Android
app, scanning opens the browser client to that share code. If a receiver has
[`fsend-android`](https://github.com/johnrichardrinehart/fsend-android), Android
opens the native app directly from the Camera app.

On Android 12 and newer, an app cannot claim `https://` links automatically
without domain permission. The HTTPS origin must serve a Digital Asset Links
file at `/.well-known/assetlinks.json` with
`delegate_permission/common.handle_all_urls`. During app installation, Android
fetches `/.well-known/assetlinks.json` and checks the `package_name` and APK
signing certificate SHA-256 fingerprints.

`assetLinksJson` defaults to `null` so the default package omits site-specific
Android package names and signing fingerprints. To embed
`/.well-known/assetlinks.json` and its pre-compressed variants into a consumer
flake or NixOS module, override `assetLinksJson`:

```nix
fsendWebPkg = inputs.fsend-web.packages.${system}.fsend-web.override {
  assetLinksJson = builtins.toJSON [
    {
      relation = [ "delegate_permission/common.handle_all_urls" ];
      target = {
        namespace = "android_app";
        package_name = cfg.androidPackageName; # "com.example.fsend"
        # [ "00:11:22:..." ]
        sha256_cert_fingerprints = cfg.androidCertFingerprints;
      };
    }
  ];
};
```

The production deployment at `https://fsend.johnrinehart.dev` uses this override
to authorize
[`fsend-android`](https://github.com/johnrichardrinehart/fsend-android)
(`dev.johnrinehart.fsend`).

## Reverse Proxy Configuration

Serve the static `fsend-web` output at `/` and proxy `/v1/*`, `/health`,
`/healthz`, and `/readyz` to `fsend server` on the same origin. Browser clients
require a WebSocket-capable reverse proxy on `/v1/sessions/*/ws`:

```nix
services.caddy.virtualHosts."fsend.example.com".extraConfig = ''
  @fsend_api path /v1/* /health /healthz /readyz
  handle @fsend_api {
    reverse_proxy http://127.0.0.1:8446
  }

  handle {
    root * ${fsendWebPkg}
    try_files {path} /index.html
    file_server {
      precompressed zstd br gzip
    }
  }
'';
```

## Verification

Format all tracked files and run all linters and end-to-end checks:

```bash
nix flake check --print-build-logs "git+file://$HOME/code/dev-worktrees/github.com/johnrichardrinehart/fsend-web/main"
```

## License

This project uses the Zero-Clause BSD license. See [`LICENSE`](LICENSE).
