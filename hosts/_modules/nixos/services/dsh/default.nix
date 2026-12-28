{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.services.dsh;
  ports = {
    web = 9803;
    tavern = 9804;
  };
  roots = [
    "data"
    "workspace"
    "cache"
    "logs"
    "backups"
  ];
  passwd = pkgs.writeText "dsh-passwd" ''
    root:x:0:0:root:/root:/bin/sh
    dsh:x:2000:2000:DSH:/data/home:/bin/bash
  '';
  group = pkgs.writeText "dsh-group" ''
    root:x:0:
    dsh:x:2000:
  '';
  mkProfile =
    profile: port:
    let
      name = "dsh-${profile}";
      package = pkgs.${name};
      state = "/var/lib/dsh/${profile}";
      inherit (cfg.${profile}) domain;
      path = with pkgs; [
        package
        package.nodejs
        package.pnpm
        bashInteractive
        bubblewrap
        coreutils
        curl
        fd
        findutils
        gawk
        git
        gnugrep
        gnused
        gnutar
        gzip
        jq
        less
        openssh
        procps
        python3
        ripgrep
        unzip
        stdenv.cc
        gnumake
        binutils
      ];
      binPath = lib.makeBinPath (
        if profile == "web" then lib.unique (path ++ cfg.web.extraPackages) else path
      );
    in
    {
      systemd.tmpfiles.rules = [
        "d ${state} 0750 root dsh - -"
        "d ${state}/root 0755 root root - -"
      ]
      ++ map (dir: "d ${state}/${dir} 0700 dsh dsh - -") roots;

      systemd.services.${name} = {
        description = "DeepSeek Harness (${profile})";
        wantedBy = [ "multi-user.target" ];
        wants = [ "network-online.target" ];
        after = [ "network-online.target" ];
        environment = {
          HOME = "/data/home";
          SHELL = "/bin/bash";
          PATH = lib.mkForce "/opt/dsh/runtime/node_modules/.bin:${binPath}:/usr/local/bin:/bin:/usr/bin";
          LD_LIBRARY_PATH = lib.makeLibraryPath [
            pkgs.stdenv.cc.cc.lib
            pkgs.zlib
          ];
          SSL_CERT_FILE = "/etc/ssl/certs/ca-certificates.crt";
          XDG_CACHE_HOME = "/cache";
          XDG_CONFIG_HOME = "/data/home/.config";
          XDG_DATA_HOME = "/data/home/.local/share";
          npm_config_cache = "/cache/npm";
          npm_config_nodedir = "${package.nodejs}";
          PNPM_HOME = "/data/home/.local/share/pnpm";
          NARB_DISABLE_NATIVE_CACHE = "1";
          TMPDIR = "/tmp";
          DSH_HOME = "/data/dsh";
          DSH_LEGACY_HOME = "/data/dsh";
          DSH_AGENTS_HOME = "/data/home/.agents";
          DSH_BACKUP_ROOT = "/backups";
          DSH_HOST = "127.0.0.1";
          DSH_PORT = toString port;
          DSH_PROFILE = profile;
          DSH_PUBLIC_URL = "https://${domain}";
          DSH_TRUSTED_HOSTS = domain;
          DSH_FORWARD_AUTH_HEADER = "X-Dsh-User";
          DSH_FORWARD_AUTH_ALLOWED_SUBJECTS = "admin";
          # Any local client with backend access can assert this identity.
          DSH_FORWARD_AUTH_TRUSTED_PROXY_CIDRS = "0.0.0.0/0,::/0";
        }
        // lib.optionalAttrs (profile == "web") {
          # Project tools are opt-in, never part of the service's startup PATH.
          MISE_EXEC_AUTO_INSTALL = "false";
          MISE_PARANOID = "config";
        }
        // lib.optionalAttrs (profile == "tavern") {
          DSH_SOURCE_ARCHIVE = "/opt/dsh/source/tavern.tar.gz";
          DSH_SOURCE_URL = package.meta.homepage;
        };
        postStart = ''
          until test -S /tmp/dsh-forward-auth-ready.sock && node /opt/dsh/scripts/readiness.mjs; do
            sleep 1
          done
        '';
        serviceConfig = {
          User = "dsh";
          Group = "dsh";
          WorkingDirectory = "/workspace";
          ExecStart = lib.getExe package;
          TimeoutStartSec = "2min";
          Restart = "on-failure";
          RestartSec = "5s";
          UMask = "0077";

          # A shared UID needs separate roots and PID namespaces: hiding only
          # the other instance's writable paths still leaves /proc/*/root.
          RootDirectory = "${state}/root";
          MountAPIVFS = true;
          PrivatePIDs = true;
          PrivateIPC = true;
          PrivateTmp = true;
          PrivateDevices = true;
          ProtectSystem = "strict";
          ProtectHome = true;
          ProtectKernelTunables = true;
          ProtectKernelModules = true;
          ProtectControlGroups = true;
          NoNewPrivileges = true;
          CapabilityBoundingSet = "";
          BindPaths = map (dir: "${state}/${dir}:/${dir}") roots;
          BindReadOnlyPaths = [
            "/nix/store"
            "${package}/opt:/opt"
            "${passwd}:/etc/passwd"
            "${group}:/etc/group"
            "/etc/hosts"
            "/etc/resolv.conf"
            "/etc/ssl/certs/ca-certificates.crt"
            "${pkgs.bashInteractive}/bin/bash:/bin/bash"
            "${pkgs.bash}/bin/sh:/bin/sh"
            "${pkgs.coreutils}/bin/env:/usr/bin/env"
          ]
          ++ lib.optionals (profile == "web") [
            "${package}/bin/mnemon:/usr/local/bin/mnemon"
            "${package}/bin/rtk:/usr/local/bin/rtk"
            "${package.tools.rtk}/share/rtk:/usr/local/share/rtk"
          ];
        };
      };

      services.caddy.virtualHosts.${domain} = {
        logFormat = null;
        extraConfig = ''
          import security_headers
          route {
            request_header -X-Dsh-User
            request_header -Remote-*
            request_header -X-Forwarded-*
            request_header -Proxy-Authorization
            forward_auth 127.0.0.1:9091 {
              uri /api/authz/forward-auth
              copy_headers Remote-User>X-Dsh-User
            }
            @unverified not header X-Dsh-User admin
            respond @unverified 403
            reverse_proxy 127.0.0.1:${toString port} {
              header_up -Authorization
            }
          }
        '';
      };
    };
in
{
  options.modules.services.dsh = {
    enable = lib.mkEnableOption "DSH Web and Tavern";
    web.domain = lib.mkOption {
      type = lib.types.str;
      default = "dsh.noirprime.com";
    };
    web.extraPackages = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      description = "Additional commands on the Web profile's PATH after its pinned runtime.";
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
          assertions = [
            {
              assertion = config.modules.services.caddy.enable;
              message = "DSH requires Caddy to be enabled.";
            }
            {
              assertion = config.modules.services.authelia.enable;
              message = "DSH requires Authelia to be enabled.";
            }
            {
              assertion = config.networking.firewall.enable;
              message = "DSH requires the host firewall.";
            }
            {
              assertion = cfg.web.domain != cfg.tavern.domain;
              message = "DSH Web and Tavern require distinct hostnames.";
            }
          ];
          modules.services.authelia.domains = [
            cfg.web.domain
            cfg.tavern.domain
          ];
          # Local workspace processes must not be able to reconfigure the proxy.
          services.caddy.enableReload = false;
          services.caddy.globalConfig = ''
            admin off
            persist_config off
          '';
          systemd.tmpfiles.rules = [ "d /var/lib/dsh 0710 root dsh - -" ];
        }
      ]
      ++ lib.mapAttrsToList mkProfile ports
    )
  );
}
