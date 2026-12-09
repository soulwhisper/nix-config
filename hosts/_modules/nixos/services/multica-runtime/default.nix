{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.services.multica-runtime;
  stateDir = "/var/lib/multica-runtime";
  profile = "nix-ops";
in
{
  options.modules.services.multica-runtime = {
    enable = lib.mkEnableOption "the Multica runtime";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.multica-cli;
      defaultText = lib.literalExpression "pkgs.multica-cli";
      description = "Multica CLI package used by the runtime.";
    };

    serverUrl = lib.mkOption {
      type = lib.types.str;
      default = "http://nas.homelab.internal:9400";
      description = "Multica API URL reachable from this runtime.";
    };

    maxConcurrentTasks = lib.mkOption {
      type = lib.types.ints.positive;
      default = 2;
      description = "Maximum number of agent runs this host executes concurrently.";
    };

    extraPackages = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      description = "Additional tools made available to the daemon and its harnesses.";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];

    users.groups.multica = { };
    users.users.multica = {
      isSystemUser = true;
      group = "multica";
      home = stateDir;
      createHome = true;
    };

    systemd.services.multica-daemon = {
      description = "Multica Agent Runtime";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];

      # The operator creates this profile during the documented PAT bootstrap.
      # Until then, leave the enabled unit inactive instead of crash-looping.
      unitConfig.ConditionPathExists = "${stateDir}/.multica/profiles/${profile}/config.json";

      environment = {
        HOME = stateDir;
        MULTICA_SERVER_URL = cfg.serverUrl;
        MULTICA_DAEMON_DEVICE_NAME = "nix-ops";
        MULTICA_DAEMON_MAX_CONCURRENT_TASKS = toString cfg.maxConcurrentTasks;
      };

      path = [
        cfg.package
        pkgs.omp
        pkgs.antigravity-cli
        pkgs.git
        pkgs.openssh
        pkgs.bash
        pkgs.coreutils
        pkgs.curl
        pkgs.jq
        pkgs.gh
        pkgs.ripgrep
        pkgs.findutils
        pkgs.gnugrep
        pkgs.gnused
        pkgs.gawk
        pkgs.gnutar
        pkgs.gzip
      ]
      ++ cfg.extraPackages;

      serviceConfig = {
        User = "multica";
        Group = "multica";
        WorkingDirectory = stateDir;
        ExecStart = lib.escapeShellArgs [
          (lib.getExe cfg.package)
          "--profile"
          profile
          "daemon"
          "start"
          "--foreground"
          "--no-auto-update"
        ];
        Restart = "on-failure";
        RestartSec = 5;
        UMask = "0077";
        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        StateDirectory = "multica-runtime";
        StateDirectoryMode = "0700";
      };
    };
  };
}
