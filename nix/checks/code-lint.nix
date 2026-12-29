# Lint the Go js/wasm engine and server patches with golangci-lint, the C WASI
# QR decoder with strict Clang C23 warnings and clang-tidy, and the web JS/CSS
# assets with Biome.
{
  lib,
  biome,
  fsendSource,
  go_1_27,
  golangci-lint,
  llvmPackages_latest,
  pkgsCross,
  quirc,
  stdenvNoCC,
}:
let
  wasiCC = pkgsCross.wasi32.stdenv.cc;
  wasiInc = "${pkgsCross.wasi32.stdenv.cc.libc.dev}/include/wasm32-wasip1";
  clangInc = "${llvmPackages_latest.clang-unwrapped.lib}/lib/clang/${lib.versions.major llvmPackages_latest.clang-unwrapped.version}/include";
  webSrc = lib.fileset.toSource {
    root = ../..;
    fileset = lib.fileset.unions [
      ../../quirc_wasm
      ../../test
      ../../wasm
      ../../web
    ];
  };
  cWarnFlags = lib.escapeShellArgs [
    "-std=c23"
    "-Werror"
    "-Wall"
    "-Wextra"
    "-Wpedantic"
    "-Wconversion"
    "-Wsign-conversion"
    "-Wshadow"
    "-Wstrict-prototypes"
    "-Wundef"
  ];
  tidyChecks = "bugprone-*,cert-*,clang-analyzer-*,misc-*,performance-*,portability-*";
in
stdenvNoCC.mkDerivation {
  name = "fsend-web-code-lint";
  src = fsendSource.upstreamSrc;
  inherit (fsendSource) patches;

  nativeBuildInputs = [
    biome
    go_1_27
    golangci-lint
    llvmPackages_latest.clang-tools
    wasiCC
  ];

  buildPhase = ''
    runHook preBuild

    export HOME="$TMPDIR"
    export GOCACHE="$TMPDIR/go-cache"
    export GOPATH="$TMPDIR/go-path"
    export GOLANGCI_LINT_CACHE="$TMPDIR/golangci-cache"
    export GOPROXY=off
    export GOTOOLCHAIN=local

    sed -i 's/^go .*/go 1.26/' go.mod
    cp -r --no-preserve=mode "${fsendSource.goModules}" vendor
    mkdir -p cmd/fsend-wasm
    cp "${webSrc}/wasm/main.go" cmd/fsend-wasm/main.go

    # Compile and static-analyze the C WASI QR layer under strict C23 warnings.
    ${wasiCC}/bin/${wasiCC.targetPrefix}clang -c ${cWarnFlags} \
      -isystem "${quirc.src}/lib" \
      "${webSrc}/quirc_wasm/quirc_wasm.c" -o "$TMPDIR/quirc_wasm.o"

    clang-tidy-unwrapped --warnings-as-errors='*' -checks='${tidyChecks}' \
      "${webSrc}/quirc_wasm/quirc_wasm.c" -- \
      --target=wasm32-unknown-wasip1 \
      -nostdinc \
      -isystem "${clangInc}" \
      -isystem "${wasiInc}" \
      ${cWarnFlags} \
      -isystem "${quirc.src}/lib"

    # Lint the patched native relay/QR packages and the js/wasm browser client.
    CGO_ENABLED=0 golangci-lint run ./internal/qrcode ./internal/relay ./internal/server ./internal/signaling
    CGO_ENABLED=0 GOOS=js GOARCH=wasm golangci-lint run ./cmd/fsend-wasm

    # Lint browser JS, test harness, and CSS without overriding Prettier formatting.
    biome lint "${webSrc}/web" "${webSrc}/test"

    runHook postBuild
  '';

  installPhase = ''
    touch "$out"
  '';
}
