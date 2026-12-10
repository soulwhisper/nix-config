{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.services.multica-runtime;
  miseInstalls = "/usr/local/share/mise/installs";
  ompDir = "${miseInstalls}/github-can1357-oh-my-pi/latest";
  antigravityDir = "${miseInstalls}/antigravity-cli/latest";
  rtkDir = "${miseInstalls}/github-rtk-ai-rtk/latest";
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

    profile = lib.mkOption {
      type = lib.types.nonEmptyStr;
      default = "nix-ops";
      description = "Persistent Multica CLI profile name used by this runtime.";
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
      home = "/var/lib/multica-runtime";
      createHome = true;
      shell = "${pkgs.shadow}/bin/nologin";
    };

    systemd.services.multica-daemon = {
      description = "Multica Agent Runtime";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];

      # The operator creates this profile during the documented PAT bootstrap.
      # Until then, leave the enabled unit inactive instead of crash-looping.
      unitConfig.ConditionPathExists = "/var/lib/multica-runtime/.multica/profiles/${cfg.profile}/config.json";

      environment = {
        HOME = "/var/lib/multica-runtime";
        PATH = lib.mkForce "${ompDir}:${antigravityDir}:${rtkDir}:${
          lib.makeBinPath (
            [
              cfg.package
              pkgs.git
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
            ++ cfg.extraPackages
          )
        }";
        MULTICA_SERVER_URL = cfg.serverUrl;
        MULTICA_DAEMON_DEVICE_NAME = cfg.profile;
        MULTICA_DAEMON_MAX_CONCURRENT_TASKS = toString cfg.maxConcurrentTasks;
        MULTICA_OMP_PATH = "${ompDir}/omp";
        MULTICA_ANTIGRAVITY_PATH = "${antigravityDir}/agy";
      };

      serviceConfig = {
        User = "multica";
        Group = "multica";
        WorkingDirectory = "/var/lib/multica-runtime";
        ExecStart = lib.escapeShellArgs [
          (lib.getExe cfg.package)
          "--profile"
          cfg.profile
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
