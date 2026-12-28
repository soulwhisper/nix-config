{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.services.caddy;
  basicAuth = cfg.basicAuthFile != null;
  authUnits = lib.optional basicAuth "caddy-basic-auth.service";
in
{
  options.modules.services.caddy = {
    enable = lib.mkEnableOption "caddy";
    authFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
    };
    basicAuthFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = "Password file for sites using the runtime CADDY_BASIC_AUTH_HASH verifier.";
    };
  };

  # certs: /var/lib/caddy/.local/share/caddy/certificates/acme-v02.api.letsencrypt.org-directory/

  config = lib.mkIf cfg.enable {
    networking.firewall.allowedTCPPorts = [
      80
      443
      64646
    ];

    systemd.tmpfiles.rules = [
      "d /var/lib/caddy 0755 caddy caddy - -"
    ];

    services.caddy = {
      enable = true;
      package = pkgs.caddy-custom;
      dataDir = "/var/lib/caddy";
      environmentFile = cfg.authFile;
      acmeCA = "https://acme-v02.api.letsencrypt.org/directory";
      enableReload = lib.mkIf basicAuth false;
      globalConfig = ''
        email {$CLOUDFLARE_EMAIL}
        acme_dns cloudflare {$CLOUDFLARE_DNS_API_TOKEN}
        storage file_system /var/lib/caddy
        auto_https disable_redirects
      ''
      + lib.optionalString basicAuth ''
        admin off
        persist_config off
      '';
      extraConfig = ''
        (security_headers) {
          header * {
            Strict-Transport-Security "max-age=63072000; includeSubDomains; preload"
            X-Content-Type-Options "nosniff"
            X-Frame-Options "SAMEORIGIN"
            X-XSS-Protection "1; mode=block"
            -Server
            Referrer-Policy strict-origin-when-cross-origin
          }
        }
      '';
      virtualHosts = {
        "http://:80" = {
          logFormat = null;
          extraConfig = "redir https://{host}{uri} 301";
        };
        "http://:64646".extraConfig = ''
          handle {
            respond /health "ok:f7k2-xQ9m-Tz3p" 200
          }
        '';
      };
    };

    # Only the helper gets the plaintext. Caddy receives the verifier at startup.
    systemd.services.caddy-basic-auth = lib.mkIf basicAuth {
      description = "Derive the Caddy Basic Auth password verifier";
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        DynamicUser = true;
        LoadCredential = [ "password:${cfg.basicAuthFile}" ];
        RuntimeDirectory = "caddy-basic-auth";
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
        printf 'CADDY_BASIC_AUTH_HASH=%s\n' "$hash" > "$RUNTIME_DIRECTORY/caddy.env"
      '';
    };

    systemd.services.caddy = {
      requires = authUnits;
      after = authUnits;
      partOf = authUnits;
      serviceConfig = {
        ProtectHome = lib.mkForce false; # avoid file_server 403
        EnvironmentFile = lib.optional basicAuth "/run/caddy-basic-auth/caddy.env";
        AmbientCapabilities = [ "CAP_NET_BIND_SERVICE" ];
        CapabilityBoundingSet = [ "CAP_NET_BIND_SERVICE" ];
      };
    };
  };
}
