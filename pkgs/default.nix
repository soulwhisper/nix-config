# Custom packages, that can be defined similarly to ones from nixpkgs
# You can build them using 'nix build .#example' or (legacy) 'nix-build -A example'
{
  inputs,
  pkgs ? import <nixpkgs> { },
  ...
}:
{
  caddy-custom = pkgs.callPackage ./caddy-custom { };
  dsh-tavern = pkgs.callPackage ./dsh-tavern { };
  dsh-web = pkgs.callPackage ./dsh-web { };
  ii-dots = pkgs.callPackage ./ii-dots { };
  inir = pkgs.callPackage ./inir { };
  kubecolor-catppuccin = pkgs.callPackage ./kubecolor-catppuccin { };
  kubectl-switch = pkgs.callPackage ./kubectl-switch { };
  multica-cli = pkgs.callPackage ./multica-cli { };
  rime-moqi-yinxing = pkgs.callPackage ./rime-moqi-yinxing { };
  talos-api = pkgs.callPackage ./talos-api { };
}
