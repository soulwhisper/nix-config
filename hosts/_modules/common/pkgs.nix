{ pkgs, ... }:
let
  toolsets = import ../../../lib/toolsets.nix { inherit pkgs; };
in
{
  _module.args = { inherit toolsets; };
  home-manager.extraSpecialArgs = { inherit toolsets; };

  environment.systemPackages = [ pkgs.bashInteractive ] ++ toolsets.system;
}
