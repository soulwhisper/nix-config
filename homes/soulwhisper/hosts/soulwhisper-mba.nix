{
  config,
  lib,
  pkgs,
  ...
}:
{
  modules = {
    kubernetes.enable = true;
    security._1password-cli.enable = true;
  };

  # temporary fix tls 1.2 issue with brew managed mise, until nixpkgs >= 2026.12.2
  programs.mise = {
     package = lib.mkForce null;
     enableBashIntegration = lib.mkForce false;
     enableFishIntegration = lib.mkForce false;
   };
   programs.bash.initExtra = lib.mkAfter ''
     eval "$(/opt/homebrew/bin/mise activate bash)"
   '';
}
