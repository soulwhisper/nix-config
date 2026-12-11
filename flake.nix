{
  description = "soulwhisper's Nix Flake";

  inputs = {
    # Nixpkgs and unstable
    nixpkgs.url = "https://channels.nixos.org/nixos-26.11/nixexprs.tar.zst";
    nixpkgs-unstable.url = "https://channels.nixos.org/nixpkgs-unstable/nixexprs.tar.zst";

    # Rex - terminal multiplexer and personal server
    rex.url = "https://pkgs.superlogical.com/rex/nix/stable.tar.gz";

    # home-manager - home user+dotfile manager
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # hermes-agent - native agent package, pinned to the upstream v1.0.2 tag.
    # Keep upstream's locked nixpkgs: its package carries a patched patchelf
    # that does not apply to the older patchelf in nixos-26.11.
    hermes-agent = {
      # v1.0.2 tag commit; tarball input keeps CI and local hashes identical.
      url = "tarball+https://github.com/NousResearch/hermes-agent/archive/750c82d8c6ea29fe0d431cd71d4baef86692eb64.tar.gz";
      inputs.home-manager.follows = "home-manager";
    };

    # nix-darwin - nix modules for darwin (MacOS)
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/nix-darwin-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # catppuccin - Soothing pastel theme for Nix
    catppuccin = {
      url = "github:catppuccin/nix/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # sops-nix - secrets with mozilla sops
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # disko - declarative disk partitioning and formatting
    disko = {
      url = "github:nix-community/disko/latest";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Krewfile - Declarative krew plugin management
    krewfile = {
      url = "github:brumhard/krewfile";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs:
    let
      systems = [
        "aarch64-darwin"
        "x86_64-linux"
      ];
      mkPkgsWithSystem =
        system:
        import inputs.nixpkgs {
          localSystem = system;
          config.allowUnfree = true;
          overlays = [
            # custom packages from ./pkgs (was overlays/default.nix `additions`)
            (
              final: _prev:
              import ./pkgs {
                pkgs = final;
                inherit inputs;
              }
            )
            # `pkgs.unstable` passthrough (was `unstable-packages`)
            (final: _prev: {
              unstable = import inputs.nixpkgs-unstable {
                localSystem = final.stdenv.hostPlatform.system;
                config.allowUnfree = true;
              };
            })
          ];
        };
      mkSystemLib = import ./lib/mkSystem.nix { inherit inputs mkPkgsWithSystem; };
    in
    {
      # accessible via `nix build .#<name>`
      packages = builtins.listToAttrs (
        map (system: {
          name = system;
          value = import ./pkgs {
            pkgs = mkPkgsWithSystem system;
            inherit inputs;
          };
        }) systems
      );

      nixosConfigurations = {
        # nixos builds
        nix-dev = mkSystemLib.mkNixosSystem "x86_64-linux" "nix-dev";
        nix-ops = mkSystemLib.mkNixosSystem "x86_64-linux" "nix-ops";
      };

      darwinConfigurations = {
        # darwin builds
        soulwhisper-mba = mkSystemLib.mkDarwinSystem "aarch64-darwin" "soulwhisper-mba";
        soulwhisper-studio = mkSystemLib.mkDarwinSystem "aarch64-darwin" "soulwhisper-studio";
      };

      # Convenience output that aggregates the outputs for home, nixos.
      # Also used in ci to build targets generally.
      ciSystems =
        let
          nixos = inputs.nixpkgs.lib.genAttrs (builtins.attrNames inputs.self.nixosConfigurations) (
            attr: inputs.self.nixosConfigurations.${attr}.config.system.build.toplevel
          );
          darwin = inputs.nixpkgs.lib.genAttrs (builtins.attrNames inputs.self.darwinConfigurations) (
            attr: inputs.self.darwinConfigurations.${attr}.system
          );
        in
        nixos // darwin;
    };
}
