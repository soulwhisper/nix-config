{
  description = "Bootstrap flake for nixos";

  inputs = {
    # Nixpkgs
    nixpkgs.url = "https://channels.nixos.org/nixos-26.11/nixexprs.tar.zst";

    # Disko - declarative disk partitioning and formatting
    disko = {
      url = "github:nix-community/disko/latest";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      disko,
      nixpkgs,
    }:
    {
      nixosConfigurations.nixos = nixpkgs.legacyPackages.x86_64-linux.nixos [
        ./configuration.nix
        disko.nixosModules.disko
      ];
    };
}
