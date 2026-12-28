{
  config,
  lib,
  ...
}:
{
  config = {
    sops = {
      defaultSopsFile = ./secrets.sops.yaml;

      # services enabled by optional modules
      secrets = {
        "networking/cloudflare/auth" = lib.mkIf config.modules.services.caddy.enable {
          owner = config.users.users.caddy.name;
          restartUnits = [ "caddy.service" ];
        };
        "apps/default/auth" = {
          owner = config.users.users.hermes.name;
          restartUnits = [
            "hermes-gateway.service"
          ]
          ++ lib.optional config.modules.services.authelia.enable "authelia-main.service";
        };
        "apps/hermes/env" = {
          owner = config.users.users.hermes.name;
          restartUnits = [ "hermes-gateway.service" ];
        };
      };
    };
  };
}
