{
  lib,
  stdenvNoCC,
  brotli,
  findutils,
  fsend,
  fsendSource,
  go_1_27,
  gzip,
  nodejs,
  pkgsCross,
  quirc,
  zstd,
  assetLinksJson ? null,
}:
let
  wasiCC = pkgsCross.wasi32.stdenv.cc;
  webSrc = lib.fileset.toSource {
    root = ../..;
    fileset = lib.fileset.unions [
      ../../quirc_wasm
      ../../test
      ../../wasm
      ../../web
    ];
  };
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "fsend-web";
  inherit (fsendSource) version patches;
  src = fsendSource.upstreamSrc;

  nativeBuildInputs = [
    brotli
    findutils
    go_1_27
    gzip
    nodejs
    wasiCC
    zstd
  ];

  postPatch = ''
    sed -i 's/^go .*/go 1.26/' go.mod
    ln -s ${fsendSource.goModules} vendor
    mkdir -p cmd/fsend-wasm
    cp ${webSrc}/wasm/main.go cmd/fsend-wasm/main.go
  '';

  buildPhase = ''
    runHook preBuild

    export HOME="$TMPDIR/go-home"
    export GOCACHE="$TMPDIR/go-cache"
    export GOTOOLCHAIN=local
    mkdir -p "$HOME" "$GOCACHE" dist

    GOOS=js GOARCH=wasm go build \
      -buildvcs=false \
      -mod=vendor \
      -trimpath \
      -ldflags="-s -w -X=github.com/polius/fsend/internal/version.Version=${finalAttrs.version}" \
      -o dist/fsend.wasm \
      ./cmd/fsend-wasm

    ${wasiCC}/bin/${wasiCC.targetPrefix}clang \
      -std=c23 \
      -O3 \
      -I${quirc.src}/lib \
      -c ${webSrc}/quirc_wasm/quirc_wasm.c \
      -o "$TMPDIR/quirc_wasm.o"

    ${wasiCC}/bin/${wasiCC.targetPrefix}clang \
      -O3 \
      -mexec-model=reactor \
      -I${quirc.src}/lib \
      ${quirc.src}/lib/decode.c \
      ${quirc.src}/lib/identify.c \
      ${quirc.src}/lib/quirc.c \
      ${quirc.src}/lib/version_db.c \
      "$TMPDIR/quirc_wasm.o" \
      -lm \
      -Wl,--strip-all \
      -o dist/quirc.wasm

    cp ${go_1_27}/share/go/lib/wasm/wasm_exec.js dist/wasm_exec.js
    cp -r ${webSrc}/web/. dist/
    chmod -R u+w dist
    ${lib.optionalString (assetLinksJson != null) ''
      mkdir -p dist/.well-known
      printf '%s\n' ${lib.escapeShellArg assetLinksJson} > dist/.well-known/assetlinks.json
    ''}

    runHook postBuild
  '';

  doCheck = stdenvNoCC.buildPlatform.canExecute stdenvNoCC.hostPlatform;

  checkPhase = ''
    runHook preCheck

    for js_file in dist/app.js dist/worker.js dist/vfs.js ${webSrc}/test/e2e.mjs; do
      node --check "$js_file"
    done

    FSEND_BIN="${fsend}/bin/fsend" \
    FSEND_WASM="$PWD/dist/fsend.wasm" \
    QUIRC_WASM="$PWD/dist/quirc.wasm" \
    WASM_EXEC_JS="$PWD/dist/wasm_exec.js" \
    VFS_JS="$PWD/dist/vfs.js" \
      node ${webSrc}/test/e2e.mjs

    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out"
    cp -r dist/. "$out/"

    while IFS= read -r asset; do
      zstd -q -19 -k "$asset"
      brotli -q 11 -k "$asset"
      gzip -9 -n -k "$asset"
    done < <(
      find "$out" -type f \( \
        -name '*.wasm' -o \
        -name '*.js' -o \
        -name '*.css' -o \
        -name '*.html' -o \
        -name '*.svg' -o \
        -name '*.json' \
      \)
    )

    runHook postInstall
  '';

  meta = {
    description = "Browser WebAssembly client for polius/fsend";
    homepage = "https://github.com/johnrichardrinehart/fsend-web";
    license = lib.licenses.bsd0;
    platforms = lib.platforms.linux;
  };
})
