{ inputs, ... }:
{
  imports = [
    inputs.git-hooks.flakeModule
    inputs.treefmt-nix.flakeModule
  ];

  perSystem =
    {
      config,
      fsendSource,
      pkgs,
      ...
    }:
    {
      treefmt = {
        projectRootFile = "flake.nix";
        flakeCheck = false;
        programs = {
          actionlint.enable = true;
          clang-format.enable = true;
          deadnix.enable = true;
          gofumpt.enable = true;
          nixfmt.enable = true;
          prettier.enable = true;
          shellcheck.enable = true;
          shfmt.enable = true;
          statix.enable = true;
          typos.enable = true;
          yamllint = {
            enable = true;
            settings = {
              extends = "default";
              rules = {
                comments.min-spaces-from-content = 1;
                document-start = "disable";
                line-length.max = 120;
                truthy.allowed-values = [
                  "true"
                  "false"
                  "on"
                  "off"
                ];
              };
            };
          };
        };
        settings.formatter = {
          markdownlint = {
            command = "${pkgs.markdownlint-cli2}/bin/markdownlint-cli2";
            includes = [ "*.md" ];
          };
          shellcheck.includes = [
            "*.sh"
            ".envrc"
          ];
          shfmt.includes = [
            "*.sh"
            ".envrc"
          ];
        };
      };

      pre-commit.settings.hooks = {
        treefmt.enable = true;
        check-added-large-files.enable = true;
        check-merge-conflicts.enable = true;

        flake-check-before-push = {
          enable = true;
          name = "authoritative Nix checks";
          entry = "${pkgs.nix}/bin/nix flake check --print-build-logs";
          always_run = true;
          pass_filenames = false;
          require_serial = true;
          stages = [ "pre-push" ];
        };
      };

      checks = {
        inherit (config.packages)
          fsend
          fsend-web
          ;
        lint-policy = pkgs.callPackage ../checks/lint-policy.nix { };
        code-lint = pkgs.callPackage ../checks/code-lint.nix { inherit fsendSource; };
      };

      devShells.default = pkgs.mkShell {
        packages = [
          pkgs.biome
          pkgs.go_1_27
          pkgs.gofumpt
          pkgs.golangci-lint
          pkgs.gopls
          pkgs.llvmPackages_latest.clang-tools
          pkgs.nixd
          pkgs.nodejs
        ];
        shellHook = config.pre-commit.installationScript;
      };
    };
}
