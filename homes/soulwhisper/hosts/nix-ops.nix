{
  config,
  lib,
  pkgs,
  ...
}:
{
  modules = {
    development.systemMiseHarnesses = true;
    kubernetes.enable = true;
    security._1password-cli.enable = true;
  };

  services.rex.enable = true;

  # Restart on both home-manager switch and nixos-rebuild switch.
  systemd.user.services.rex.Unit.X-SwitchMethod = "restart";
}
