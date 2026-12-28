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
      id = 880;
      subId = 200000;
      subnet = "10.89.30";
    };
    tavern = {
      id = 881;
      subId = 300000;
      subnet = "10.89.31";
    };
  };
  profileOptions = profile: _: {
    domain = lib.mkOption { type = lib.types.str; };
    image = lib.mkOption {
      type = lib.types.strMatching "ghcr[.]io/soulwhisper/dsh-${profile}(:[0-9][A-Za-z0-9.-]*|@sha256:[a-f0-9]{64})";
    };
  };
  mkProfile =
    profile:
    {
      id,
      subId,
      subnet,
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
      inherit (cfg.${profile}) domain image;
      address = "${subnet}.2";
      gateway = "${subnet}.1";
      # Map the image's node account to this service, not the host operator.
      # All other IDs, including container root, use private subordinate IDs.
      mapIds = kind: [
        "--${kind}map=0:${toString subId}:1000"
        "--${kind}map=1000:${toString id}:1"
        "--${kind}map=1001:${toString (subId + 1000)}:64535"
      ];
    in
    {
      users.groups.${name}.gid = id;
      users.users.${name} = {
        uid = id;
        group = name;
        isSystemUser = true;
        home = state;
        shell = pkgs.shadow + "/bin/nologin";
        subUidRanges = [
          {
            startUid = subId;
            count = 65535;
          }
        ];
        subGidRanges = [
          {
            startGid = subId;
            count = 65535;
          }
        ];
      };
      systemd.tmpfiles.rules = map (path: "d ${path} 0700 ${name} ${name} - -") (
        [ state ] ++ map (mount: "${state}/${mount}") mounts
      );

      # Each bridge has only two usable IPs. The gateway alone is not proof
      # of identity: all local processes share that source address.
      networking.nftables.tables.${name} = {
        family = "ip";
        content = ''
          chain output {
            type filter hook output priority filter; policy accept;
            ip daddr ${address} tcp dport 3080 meta skuid != ${toString config.ids.uids.caddy} drop
          }
          chain forward {
            type filter hook forward priority filter; policy accept;
            ip daddr ${address} ct state { new, invalid, untracked } drop
          }
        '';
      };
      systemd.services."podman-${name}" = {
        after = [ "nftables.service" ];
        bindsTo = [ "nftables.service" ];
        preStart = ''
          podman network create --ignore --disable-dns --subnet=${subnet}.0/30 --gateway=${gateway} ${name}
        '';
        serviceConfig = {
          RestartSec = 10;
          TimeoutStartSec = lib.mkForce 600;
        };
      };
      virtualisation.oci-containers.containers.${name} = {
        inherit image;
        user = "1000:1000";
        networks = [ name ];
        volumes = map (mount: "${state}/${mount}:/${mount}:rw,nosuid,nodev") mounts;
        environment = {
          DSH_HOST = address;
          DSH_PORT = "3080";
          DSH_PUBLIC_URL = "https://${domain}";
          DSH_TRUSTED_HOSTS = domain;
          DSH_FORWARD_AUTH_HEADER = "X-Dsh-User";
          DSH_FORWARD_AUTH_ALLOWED_SUBJECTS = cfg.username;
          DSH_FORWARD_AUTH_TRUSTED_PROXY_CIDRS = "${gateway}/32";
          DSH_FORWARD_AUTH_MAX_CONNECTION_SECONDS = "900";
        };
        capabilities.ALL = false;
        podman.sdnotify = "healthy";
        extraOptions = [
          "--ip=${address}"
          "--read-only"
          "--security-opt=no-new-privileges"
          "--tmpfs=/tmp:rw,nosuid,nodev,noexec,mode=1777,size=256m"
          "--pids-limit=256"
          "--memory=2g"
          "--health-cmd=node /opt/dsh/scripts/readiness.mjs"
          "--health-start-period=90s"
          "--health-on-failure=kill"
        ]
        ++ mapIds "uid"
        ++ mapIds "gid";
      };
      services.caddy.virtualHosts.${domain} = {
        logFormat = null;
        extraConfig = ''
          import security_headers
          basic_auth {
            ${cfg.username} {$DSH_PASSWORD_HASH}
          }
          reverse_proxy ${address}:3080 {
            header_up -Authorization
            header_up X-Dsh-User {http.auth.user.id}
          }
        '';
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
