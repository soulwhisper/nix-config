{
  config,
  lib,
  pkgs,
  ...
}:
let
  autheliaKey = lib.mkIf config.modules.services.authelia.enable {
    restartUnits = [ "authelia-main.service" ];
    sopsFile = ./nixos.sops.yaml;
  };
in
{
  config = {
    environment.systemPackages = [
      pkgs.sops
      pkgs.age
    ];

    sops = {
      # :: age
      age = {
        keyFile = "${config.users.users.soulwhisper.home}/.config/age/nix.key";
        generateKey = false;
      };

      # :: secrets
      secrets = {
        "apps/authelia/jwt" = autheliaKey;
        "apps/authelia/storage" = autheliaKey;
        "networking/easytier/config" = {
          owner = config.users.users.appuser.name;
          restartUnits = [ "easytier.service" ];
          sopsFile = ./nixos.sops.yaml;
        };
        "users/soulwhisper/password" = {
          neededForUsers = true;
          sopsFile = ./nixos.sops.yaml;
        };
      };
    };
  };
}
