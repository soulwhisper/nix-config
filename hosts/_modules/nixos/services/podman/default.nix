{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.services.podman;

  # Containers run by a user without a home share one private Podman store.
  rootlessUsers = lib.groupBy (c: c.podman.user) (
    lib.filter (
      c: c.podman.user != "root" && config.users.users.${c.podman.user}.home == "/var/empty"
    ) (lib.attrValues config.virtualisation.oci-containers.containers)
  );
  storageDir = user: "/var/lib/${user}/podman";
  mkRootlessServices =
    user: containers:
    let
      inherit (config.users.users.${user}) uid;
      environment = {
        XDG_CONFIG_HOME = "${storageDir user}/config";
        XDG_DATA_HOME = storageDir user;
      };
    in
    lib.genAttrs (map (c: c.serviceName) containers) (_: {
      inherit environment;
    })
    # Podman schedules health checks in the user's systemd manager.
    // lib.optionalAttrs (uid != null) {
      "user@${toString uid}" = {
        overrideStrategy = "asDropin";
        inherit environment;
      };
    };
in
{
  options.modules.services.podman = {
    enable = lib.mkEnableOption "podman";
  };

  config = lib.mkIf cfg.enable {
    # : compose support
    environment.systemPackages = with pkgs; [
      docker-compose
    ];

    # : dns-resolving, needs 53/udp on 'podman*'(nftables)
    # https://github.com/NixOS/nixpkgs/issues/226365
    # networking.firewall.interfaces."podman*".allowedUDPPorts = [53 5353];
    # networking.dhcpcd.IPv6rs = false;
    # virtualisation.podman.defaultNetwork.settings.dns_enabled = true;

    systemd.tmpfiles.rules = lib.mapAttrsToList (
      user: _: "d ${storageDir user} 0700 ${user} ${config.users.users.${user}.group} - -"
    ) rootlessUsers;
    systemd.services = lib.mkMerge (lib.mapAttrsToList mkRootlessServices rootlessUsers);

    # Only containers with the io.containers.autoupdate label are updated.
    systemd.timers.podman-auto-update = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = "daily";
        Persistent = true;
        RandomizedDelaySec = 3600;
      };
    };

    virtualisation = {
      oci-containers.backend = "podman";
      podman = {
        enable = true;
        dockerCompat = true;
        dockerSocket.enable = true;
        autoPrune = {
          enable = true;
          dates = "weekly";
          flags = [ "--all" ];
        };
      };
    };
  };
}
