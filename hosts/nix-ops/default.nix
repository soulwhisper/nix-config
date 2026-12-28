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

  # Spec: 4C8G, 100GB, ESXi VM;
  # Address: 10.10.0.200; unifi portal: https://10.10.0.200:9801

  config = {
    # services.qemuGuest.enable = true;
    virtualisation.vmware.guest.enable = true;

    modules = {
      filesystems.xfs.enable = true;
      services = {
        adguard.enable = true;

        # : Networking
        mihomo.enable = lib.mkForce false;
        caddy.enable = true;
        caddy.authFile = config.sops.secrets."networking/cloudflare/auth".path;

        # : Monitoring
        scrutiny.enable = false;
        smartd.enable = false;
        nut.enable = false;

        # : Infrastructure
        # tailscale.enable = true;
        # tailscale.derper.enable = true;
        unifi-server.enable = true; # ep=:9801
        vector.enable = true; # ep=:514

        # : Agents
        multica-runtime.enable = true;
        dsh = {
          enable = true;
          username = "soulwhisper";
          passwordFile = config.sops.secrets."apps/default/auth".path;
          web = {
            domain = "dsh.noirprime.com";
            image = "ghcr.io/soulwhisper/dsh-web@sha256:c2592b402977a06ece95ca19fe0c382027ef7b45219caf8828feafb14222b406";
          };
          tavern = {
            domain = "tavern.noirprime.com";
            image = "ghcr.io/soulwhisper/dsh-tavern@sha256:e97ee4809e82ca0e8c5716772d217a713f5b5d9d78214e3e88181432bb5d6d4d";
          };
        };
        hermes-agent = {
          enable = true;
          authFile = config.sops.secrets."apps/default/auth".path;
          extraEnvFile = config.sops.secrets."apps/hermes/env".path;
        };

        # : Services migrated to NAS
        versitygw.enable = false; # ep=:9000,9001
        meshcentral.enable = false; # ep=:9203
        talos.api.enable = false; # ep=:9300

        nfs4 = {
          enable = false; # all_squash = 2000:2000
          exports.default = {
            path = "/var/lib/shared";
            subnet = "10.10.0.0/24";
          };
        };
        sftpgo.enable = false;
        timemachine.enable = false;
      };
    };
  };
}
