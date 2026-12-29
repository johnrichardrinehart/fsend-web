{
  description = "Browser WebAssembly client for polius/fsend post-quantum encrypted file transfer";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];

      imports = [ inputs.flake-parts.flakeModules.partitions ];

      perSystem =
        {
          config,
          fsendSource,
          pkgs,
          ...
        }:
        {
          _module.args.fsendSource = import ./nix/fsend-source.nix { inherit pkgs; };

          packages = {
            default = config.packages.fsend-web;
            fsend = pkgs.callPackage ./nix/packages/fsend.nix { inherit fsendSource; };
            fsend-web = pkgs.callPackage ./nix/packages/fsend-web.nix {
              inherit fsendSource;
              inherit (config.packages) fsend;
            };
          };
        };

      # Isolate development tools from package consumers.
      partitionedAttrs = {
        checks = "dev";
        devShells = "dev";
        formatter = "dev";
      };

      partitions.dev = {
        extraInputsFlake = ./dev;
        module = import ./nix/flake/dev-partition.nix;
      };
    };
}
