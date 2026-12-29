{
  lib,
  buildGo127Module,
  fsendSource,
  installShellFiles,
  stdenv,
  versionCheckHook,
}:
buildGo127Module (finalAttrs: {
  pname = "fsend";
  inherit (fsendSource) version patches vendorHash;
  src = fsendSource.upstreamSrc;

  subPackages = [ "cmd/fsend" ];

  nativeBuildInputs = [ installShellFiles ];

  ldflags = [
    "-s"
    "-w"
    "-X=github.com/polius/fsend/internal/version.Version=${finalAttrs.version}"
  ];

  postBuild = lib.optionalString (stdenv.buildPlatform.canExecute stdenv.hostPlatform) ''
    go run -tags fsend_man -ldflags "$ldflags" ./cmd/fsend __man manpages
  '';

  # Skip the three TestPairOverInternet_* tests that require a non-loopback
  # interface for pion/ice host candidate gathering inside the Nix sandbox.
  checkTargets = [ "./..." ];
  preCheck = ''
    export HOME="$TMPDIR"
    export XDG_CONFIG_HOME="$TMPDIR/config"
    export XDG_CACHE_HOME="$TMPDIR/cache"
  '';
  checkFlags = [ "-skip=^TestPairOverInternet_" ];

  postInstall = lib.optionalString (stdenv.buildPlatform.canExecute stdenv.hostPlatform) ''
    installManPage manpages/*
    installShellCompletion --cmd fsend \
      --bash <($out/bin/fsend completion bash) \
      --fish <($out/bin/fsend completion fish) \
      --zsh <($out/bin/fsend completion zsh)
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  versionCheckProgramArg = "--version";
  doInstallCheck = true;

  meta = {
    description = "Peer-to-peer, end-to-end encrypted file transfer CLI and relay server";
    homepage = "https://github.com/polius/fsend";
    changelog = "https://github.com/polius/fsend/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    mainProgram = "fsend";
  };
})
