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
        "alerting/pushover/auth" = {
          owner = config.users.users.appuser.name;
          restartUnits = [ "gatus.service" ];
        };
        "apps/default/auth" = {
          owner = config.users.users.hermes.name;
          restartUnits = [ "hermes-gateway.service" ];
        };
        "apps/hermes/session-token-env" = {
          sopsFile = ./hermes-session-token.sops.yaml;
          owner = config.users.users.hermes.name;
          restartUnits = [ "hermes-gateway.service" ];
        };
      };
    };
  };
}
