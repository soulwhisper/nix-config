{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.services.dsh;
  # Rootless Podman mirrors the LAN address inside each container and uses it
  # as the peer for connections forwarded from host loopback.
  address = lib.head (
    lib.splitString "/" (lib.head config.systemd.network.networks."10-lan".address)
  );
  profiles = {
    web = {
      uid = 880;
      port = 9803;
    };
    tavern = {
      uid = 881;
      port = 9804;
    };
  };
  ports = lib.concatMapStringsSep ", " (p: toString p.port) (lib.attrValues profiles);
  profileOptions = profile: _: {
    domain = lib.mkOption { type = lib.types.str; };
    image = lib.mkOption {
      type = lib.types.strMatching "ghcr[.]io/soulwhisper/dsh-${profile}@sha256:[a-f0-9]{64}";
    };
  };
  mkProfile =
    profile:
    { uid, port }:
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
      inherit (cfg.${profile}) domain image;
      backend = "127.0.0.1:${toString port}";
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
        ports = [ "${backend}:3080" ];
        volumes = map (mount: "${state}/${mount}:/${mount}:rw,nosuid,nodev") mounts;
        environment = {
          DSH_HOST = address;
          DSH_PUBLIC_URL = "https://${domain}";
          DSH_TRUSTED_HOSTS = domain;
          DSH_FORWARD_AUTH_HEADER = "X-Dsh-User";
          DSH_FORWARD_AUTH_ALLOWED_SUBJECTS = cfg.username;
          DSH_FORWARD_AUTH_TRUSTED_PROXY_CIDRS = "${address}/32";
        };
        capabilities.ALL = false;
        extraOptions = [
          "--userns=keep-id:uid=1000,gid=1000"
          "--read-only"
          "--security-opt=no-new-privileges"
          "--tmpfs=/tmp:rw,nosuid,nodev,noexec,mode=1777,size=256m"
          "--pids-limit=256"
          "--memory=2g"
          "--health-on-failure=kill"
        ];
      };
      services.caddy.virtualHosts = {
        "http://${domain}" = {
          logFormat = null;
          extraConfig = "redir https://${domain}{uri} 301";
        };
        ${domain} = {
          logFormat = null;
          extraConfig = ''
            import security_headers
            basic_auth {
              ${cfg.username} {$DSH_PASSWORD_HASH}
            }
            reverse_proxy ${backend} {
              header_up -Authorization
              header_up X-Dsh-User {http.auth.user.id}
            }
          '';
        };
      };
    };
in
{
  options.modules.services.dsh = lib.mapAttrs profileOptions profiles // {
    enable = lib.mkEnableOption "isolated DSH Web and Tavern instances";
    passwordFile = lib.mkOption { type = lib.types.path; };
    username = lib.mkOption { type = lib.types.strMatching "[A-Za-z0-9._+-]+"; };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge (
      [
        {
          modules.services.podman.enable = true;
          assertions = [
            {
              assertion = config.modules.services.caddy.enable && config.networking.nftables.enable;
              message = "DSH requires Caddy and nftables to enforce the trusted proxy boundary.";
            }
          ];
          systemd.tmpfiles.rules = [ "d /var/lib/dsh 0711 root root - -" ];

          # Loopback alone does not authenticate the sender of X-Dsh-User.
          networking.nftables.tables.dsh = {
            family = "ip";
            content = ''
              chain output {
                type filter hook output priority filter; policy accept;
                ip daddr 127.0.0.1 tcp dport { ${ports} } meta skuid != ${toString config.ids.uids.caddy} reject with tcp reset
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
              LoadCredential = [ "password:${cfg.passwordFile}" ];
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
