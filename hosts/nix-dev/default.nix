{
  config,
  lib,
  pkgs,
  ...
}:
{
  imports = [
    ./disko.nix
    ./hardware-configuration.nix
    ./networking.nix
    ./secrets.nix
  ];

  # spec: 4C8G, 1TB, SmartX VM;

  config = {
    # This is a must if "/home" is isolated from "/", for sops.
    fileSystems."/home".neededForBoot = true;

    # Replaced by the vendor SMTX VMTools agent below.
    # mkdir -p /mnt/iso && mount -o loop /dev/sr0 /mnt/iso
    # services.qemuGuest.enable = true;
    # virtualisation.vmware.guest.enable = true;

    networking.firewall.allowedTCPPorts = [ 64646 ];
    services.caddy.virtualHosts."http://:64646".extraConfig = ''
      handle {
        respond /health "ok:f7k2-xQ9m-Tz3p" 200
      }
    '';
    systemd.services.caddy.serviceConfig.ProtectHome = lib.mkForce false; # file_server

    modules = {
      filesystems.xfs.enable = true;
      services = {
        adguard.enable = true;
        caddy.enable = true;
        caddy.authFile = config.sops.secrets."networking/cloudflare/auth".path;

        # : Networking
        easytier.networks = [
          "172.19.161.0/24"
          "172.19.162.0/24"
          "172.19.163.0/24"
          "172.19.164.0/24"
          "172.19.165.0/24"
        ];
        tailscale.enable = true;

        # : Monitoring
        scrutiny.enable = false;
        smartd.enable = false;
        nut.enable = false;

        # : Virtualization
        smartx-agent.enable = true;

        # : Main
        versitygw.enable = true; # ep=:9000,9001
        versitygw.authFile = config.sops.secrets."storage/versitygw/auth".path;

        # : TEST
        netbox.enable = false; # sub=box

        # : Others
        kms.enable = true;
        nfs4 = {
          enable = false; # all_squash = 2000:2000
          exports.default = {
            path = "/var/lib/shared";
            subnet = "172.19.162.0/24";
          };
        };
      };
    };
  };
}
