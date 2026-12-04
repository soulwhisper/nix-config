{
  config,
  lib,
  pkgs,
  ...
}:
{
  config = {
    environment.systemPackages = [
      pkgs.sops
      pkgs.age
    ];

    sops = {
      # :: age
      age = {
        keyFile = "${config.users.users.soulwhisper.home}/.config/age/nixos.key";
        generateKey = false;
      };

      # :: secrets
      # services enabled by default
      secrets = {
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
