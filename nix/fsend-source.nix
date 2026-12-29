# Shared upstream polius/fsend v1.24.1 source, vendored Go modules, and WebSocket
# relay + QR share-URI patches.
{
  pkgs,
}:
let
  inherit (pkgs) lib;
  version = "1.24.1";

  patchSrc = lib.fileset.toSource {
    root = ../.;
    fileset = ../patches;
  };

  upstreamSrc = pkgs.fetchFromGitHub {
    owner = "polius";
    repo = "fsend";
    tag = "v${version}";
    hash = "sha256-LH3EOtoqP+G40ZyNK9mTkAzG9zarwTlOzEgPjTHA6t0=";
  };

  vendorHash = "sha256-ETOB3DtDbHBD+haa00AIhbyQUkONX/W7dcszGPWctok=";

  patches = [
    "${patchSrc}/patches/fsend-qr.patch"
    "${patchSrc}/patches/fsend-web.patch"
  ];

  vendorProbe = pkgs.buildGo127Module {
    pname = "fsend";
    inherit
      version
      patches
      vendorHash
      ;
    src = upstreamSrc;
    subPackages = [ "cmd/fsend" ];
  };
in
{
  inherit
    version
    upstreamSrc
    patches
    vendorHash
    ;
  inherit (vendorProbe) goModules;
}
