{
  config,
  pkgs,
  ...
}:
{
  config = {
    sops = {
      defaultSopsFile = ./secrets.sops.yaml;

      # services enabled by optional modules
      secrets = {
        "networking/cloudflare/auth" = {
          owner = config.users.users.caddy.name;
          restartUnits = [ "caddy.service" ];
        };
        "apps/default/auth" = {
          owner = config.users.users.hermes.name;
          restartUnits = [
            "hermes-gateway.service"
            "caddy-basic-auth.service"
          ];
        };
        "apps/hermes/env" = {
          owner = config.users.users.hermes.name;
          restartUnits = [ "hermes-gateway.service" ];
        };
      };
    };
  };
}
