{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.services.authelia;
  python = pkgs.python3.withPackages (ps: [ ps.argon2-cffi ]);

  # Authelia requires a cookie scope even for header-only auth, and at least
  # one rule with default_policy = deny. With no consumers, allow nothing.
  domains = if cfg.domains == [ ] then [ "authelia.invalid" ] else lib.unique cfg.domains;
in
{
  options.modules.services.authelia = {
    enable = lib.mkEnableOption "Authelia HTTP Basic authorization";
    authFile = lib.mkOption {
      type = lib.types.externalPath;
      description = "Runtime file containing the admin password as a single bare line.";
    };
    domains = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Exact hostnames on which admin may authenticate. An empty list denies all access.";
    };
  };

  config = lib.mkIf cfg.enable {
    services.authelia.instances.main = {
      enable = true;
      secrets = {
        jwtSecretFile = config.sops.secrets."apps/authelia/jwt".path;
        storageEncryptionKeyFile = config.sops.secrets."apps/authelia/storage".path;
      };
      settings = {
        log.level = "warn";
        server = {
          address = "tcp://127.0.0.1:9091/";
          endpoints.authz.forward-auth = {
            implementation = "ForwardAuth";
            authn_strategies = [
              {
                name = "HeaderAuthorization";
                schemes = [ "basic" ];
              }
            ];
          };
        };
        authentication_backend = {
          file.path = "/run/authelia-main/users.yml";
          password_reset.disable = true;
          password_change.disable = true;
        };
        access_control = {
          default_policy = "deny";
          rules = [
            (
              if cfg.domains == [ ] then
                {
                  domain = domains;
                  policy = "deny";
                }
              else
                {
                  domain = domains;
                  subject = [ "user:admin" ];
                  policy = "one_factor";
                }
            )
          ];
        };
        session.cookies = map (domain: {
          inherit domain;
          authelia_url = "https://${domain}";
        }) domains;
        storage.local.path = "/var/lib/authelia-main/db.sqlite3";
        notifier.filesystem.filename = "/var/lib/authelia-main/notifications.txt";
      };
    };

    systemd.services.authelia-main.serviceConfig = {
      RuntimeDirectory = "authelia-main";
      RuntimeDirectoryMode = "0700";
      UMask = "0077";
      LoadCredential = [ "password:${cfg.authFile}" ];
      # Generate the account before the native module runs validate-config.
      ExecStartPre = lib.mkBefore [ "${python}/bin/python3 ${./generate-users.py}" ];
    };
  };
}
