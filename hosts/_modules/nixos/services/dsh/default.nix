{
  config,
  lib,
  ...
}:
let
  cfg = config.modules.services.dsh;
  login = "admin";
  profiles = {
    web = {
      port = 9803;
      image = "ghcr.io/soulwhisper/dsh-web@sha256:c2592b402977a06ece95ca19fe0c382027ef7b45219caf8828feafb14222b406";
    };
    tavern = {
      port = 9804;
      image = "ghcr.io/soulwhisper/dsh-tavern@sha256:e97ee4809e82ca0e8c5716772d217a713f5b5d9d78214e3e88181432bb5d6d4d";
    };
  };
  mkProfile =
    profile:
    { port, image }:
    let
      name = "dsh-${profile}";
      state = "/var/lib/dsh/${profile}";
      inherit (cfg.${profile}) domain;
    in
    {
      # Only root can add entries to the mount glob.
      systemd.tmpfiles.rules = [
        "d ${state} 0750 root dsh - -"
      ]
      ++ map (dir: "d ${state}/${dir} 0700 dsh dsh - -") [
        "data"
        "workspace"
        "cache"
        "logs"
        "backups"
      ];

      systemd.services."podman-${name}".serviceConfig.RestartSec = 10;
      virtualisation.oci-containers.containers.${name} = {
        inherit image;
        podman = {
          user = "dsh";
          sdnotify = "healthy";
        };
        ports = [ "${toString port}:3080" ];
        # The release requires a concrete listener address.
        entrypoint = "/bin/sh";
        cmd = [
          "-ec"
          ''
            DSH_HOST=$(hostname -i)
            export DSH_HOST
            exec /usr/bin/tini -- /opt/dsh/scripts/entrypoint.sh
          ''
        ];
        environment = {
          # The service UID cannot probe the image user's private /home/node.
          DSH_LEGACY_HOME = "/data/dsh";
          DSH_PUBLIC_URL = "https://${domain}";
          DSH_TRUSTED_HOSTS = domain;
          DSH_FORWARD_AUTH_HEADER = "X-Dsh-User";
          DSH_FORWARD_AUTH_ALLOWED_SUBJECTS = login;
          DSH_FORWARD_AUTH_TRUSTED_PROXY_CIDRS = "0.0.0.0/0,::/0";
        };
        capabilities.ALL = false;
        extraOptions = [
          "--userns=keep-id"
          "--mount=type=glob,src=${state}/*,dst=/"
          "--read-only"
          "--security-opt=no-new-privileges"
          "--health-on-failure=kill"
        ];
      };
      services.caddy.virtualHosts.${domain} = {
        logFormat = null;
        extraConfig = ''
          import security_headers
          basic_auth {
            ${login} {$CADDY_BASIC_AUTH_HASH}
          }
          reverse_proxy 127.0.0.1:${toString port} {
            header_up -Authorization
            header_up X-Dsh-User {http.auth.user.id}
          }
        '';
      };
    };
in
{
  options.modules.services.dsh = {
    enable = lib.mkEnableOption "DSH Web and Tavern";
    authFile = lib.mkOption { type = lib.types.path; };
    web.domain = lib.mkOption {
      type = lib.types.str;
      default = "dsh.noirprime.com";
    };
    tavern.domain = lib.mkOption {
      type = lib.types.str;
      default = "tavern.noirprime.com";
    };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge (
      [
        {
          modules.services.podman.enable = true;
          modules.services.caddy.basicAuthFile = cfg.authFile;
          assertions = [
            {
              assertion = config.modules.services.caddy.enable && config.networking.firewall.enable;
              message = "DSH requires Caddy and the host firewall to keep backend ports private.";
            }
          ];

          systemd.tmpfiles.rules = [ "d /var/lib/dsh 0710 root dsh - -" ];
        }
      ]
      ++ lib.mapAttrsToList mkProfile profiles
    )
  );
}
