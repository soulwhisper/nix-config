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
        "apps/default/auth" = {
          owner = config.users.users.hermes.name;
          restartUnits = [ "hermes-gateway.service" ];
        };
        "apps/hermes/env" = {
          owner = config.users.users.hermes.name;
          restartUnits = [ "hermes-gateway.service" ];
        };
      };
    };
  };
}
