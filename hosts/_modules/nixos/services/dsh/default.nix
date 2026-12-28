{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.services.dsh;
  profiles = {
    web = {
      uid = 880;
      port = 9803;
      image = "ghcr.io/soulwhisper/dsh-web@sha256:c2592b402977a06ece95ca19fe0c382027ef7b45219caf8828feafb14222b406";
    };
    tavern = {
      uid = 881;
      port = 9804;
      image = "ghcr.io/soulwhisper/dsh-tavern@sha256:e97ee4809e82ca0e8c5716772d217a713f5b5d9d78214e3e88181432bb5d6d4d";
    };
  };
  ports = lib.concatMapStringsSep ", " (p: toString p.port) (lib.attrValues profiles);
  mkProfile =
    profile:
    {
      uid,
      port,
      image,
    }:
    let
      name = "dsh-${profile}";
      state = "/var/lib/dsh/${profile}";
      mounts = [
        "data"
        "workspace"
        "cache"
        "logs"
        "backups"
      ];
      inherit (cfg.${profile}) domain;
    in
    {
      users.groups.${name}.gid = uid;
      users.users.${name} = {
        inherit uid;
        group = name;
        isSystemUser = true;
        home = state;
        autoSubUidGidRange = true;
        linger = true;
      };
      systemd.tmpfiles.rules = map (path: "d ${path} 0700 ${name} ${name} - -") (
        [ state ] ++ map (mount: "${state}/${mount}") mounts
      );

      systemd.services."podman-${name}" = {
        after = [ "nftables.service" ];
        bindsTo = [ "nftables.service" ];
        serviceConfig.RestartSec = 10;
      };
      virtualisation.oci-containers.containers.${name} = {
        inherit image;
        podman = {
          user = name;
          sdnotify = "healthy";
        };
        ports = [ "${toString port}:3080" ];
        volumes = map (mount: "${state}/${mount}:/${mount}") mounts;
        # DSH requires a concrete IP. Rootless local forwards arrive from
        # the container's own address, not the browser's forwarded IP.
        entrypoint = "/bin/sh";
        cmd = [
          "-ec"
          ''
            DSH_HOST=$(hostname -i)
            export DSH_HOST DSH_FORWARD_AUTH_TRUSTED_PROXY_CIDRS="$DSH_HOST/32"
            exec /usr/bin/tini -- /opt/dsh/scripts/entrypoint.sh
          ''
        ];
        environment = {
          DSH_PUBLIC_URL = "https://${domain}";
          DSH_TRUSTED_HOSTS = domain;
          DSH_FORWARD_AUTH_HEADER = "X-Dsh-User";
          DSH_FORWARD_AUTH_ALLOWED_SUBJECTS = cfg.username;
        };
        capabilities.ALL = false;
        extraOptions = [
          "--userns=keep-id:uid=1000,gid=1000"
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
            ${cfg.username} {$DSH_PASSWORD_HASH}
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
    username = lib.mkOption {
      type = lib.types.strMatching "[A-Za-z0-9._+-]+";
      default = "soulwhisper";
    };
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
          assertions = [
            {
              assertion =
                config.modules.services.caddy.enable
                && config.networking.firewall.enable
                && config.networking.nftables.enable;
              message = "DSH requires Caddy and the nftables firewall to restrict backend access.";
            }
          ];
          systemd.tmpfiles.rules = [ "d /var/lib/dsh 0711 root root - -" ];

          # Loopback alone does not authenticate the sender of X-Dsh-User.
          networking.nftables.tables.dsh = {
            family = "inet";
            content = ''
              chain output {
                type filter hook output priority filter; policy accept;
                oifname "lo" tcp dport { ${ports} } meta skuid != ${toString config.ids.uids.caddy} reject with tcp reset
              }
            '';
          };

          # Keep the expanded credentials out of the admin API and autosave.
          services.caddy = {
            enableReload = false;
            globalConfig = ''
              admin off
              persist_config off
            '';
          };

          # PID 1 reads the SOPS file for this unit only. Caddy gets a runtime
          # bcrypt hash, and neither the password nor the hash enters the store.
          systemd.services.dsh-password = {
            description = "Derive the DSH HTTPS password verifier";
            serviceConfig = {
              Type = "oneshot";
              RemainAfterExit = true;
              DynamicUser = true;
              LoadCredential = [ "password:${cfg.authFile}" ];
              RuntimeDirectory = "dsh-password";
              RuntimeDirectoryMode = "0700";
              UMask = "0077";
              PrivateNetwork = true;
              ProtectHome = true;
              ProtectSystem = "strict";
              NoNewPrivileges = true;
            };
            script = ''
              set -euo pipefail
              input="$CREDENTIALS_DIRECTORY/password"
              LC_ALL=C ${pkgs.gawk}/bin/awk 'NR > 1 || !length || length > 72 {exit 1} END {if (!NR) exit 1}' "$input"
              hash=$(${lib.getExe config.services.caddy.package} hash-password --algorithm bcrypt < "$input")
              printf 'DSH_PASSWORD_HASH=%s\n' "$hash" > "$RUNTIME_DIRECTORY/caddy.env"
            '';
          };
          systemd.services.caddy = {
            requires = [ "dsh-password.service" ];
            after = [ "dsh-password.service" ];
            partOf = [ "dsh-password.service" ];
            serviceConfig.EnvironmentFile = [ "/run/dsh-password/caddy.env" ];
          };
        }
      ]
      ++ lib.mapAttrsToList mkProfile profiles
    )
  );
}
