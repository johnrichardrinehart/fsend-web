{
  lib,
  runCommand,
  gnugrep,
  findutils,
}:
let
  src = lib.fileset.toSource {
    root = ../..;
    fileset = lib.fileset.unions [
      ../../.clang-format
      ../../.editorconfig
      ../../.envrc
      ../../.github
      ../../.gitignore
      ../../LICENSE
      ../../README.md
      ../../dev
      ../../flake.lock
      ../../flake.nix
      ../../nix
      ../../patches
      ../../quirc_wasm
      ../../renovate.json
      ../../test
      ../../wasm
      ../../web
    ];
  };
in
runCommand "fsend-web-lint-policy"
  {
    nativeBuildInputs = [
      findutils
      gnugrep
    ];
  }
  ''
    cd "${src}"

    forbidden_configs=(
      _typos.toml
      typos.toml
      .typos.toml
      .clang-tidy
      statix.toml
      .statix.toml
      .shellcheckrc
      .markdownlint.json
      .markdownlint.yaml
      .markdownlint-cli2.jsonc
      .yamllint
      .yamllint.yml
      .golangci.yml
      .golangci.yaml
      biome.json
      biome.jsonc
      .eslintrc
      .eslintrc.json
      .editorconfig-checker.json
    )
    for cfg in "''${forbidden_configs[@]}"; do
      if [[ -n "$(find . -name "$cfg" -print -quit)" ]]; then
        echo "Global linter configuration file is forbidden: $cfg" >&2
        exit 1
      fi
    done

    if grep -rnPq '[-]Wno-|[s]hellcheck\s+disable|[-]-exclude' nix/ flake.nix dev/flake.nix; then
      echo "Global CLI linter exclusions are forbidden in Nix files" >&2
      exit 1
    fi

    if grep -rnPq '//\s*[n]olint|NOLINT|biome-ignore|eslint-disable' wasm/ quirc_wasm/ web/ test/; then
      echo "Linter suppressions are forbidden in source files" >&2
      exit 1
    fi

    touch "$out"
  ''
