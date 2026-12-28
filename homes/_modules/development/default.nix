{
  config,
  lib,
  pkgs,
  toolsets,
  ...
}:
let
  cfg = config.modules.development;
in
{
  options.modules.development = {
    enable = lib.mkEnableOption "development";
  };

  config = lib.mkIf cfg.enable {
    home.packages =
      (with pkgs; [
        awscli2
        minijinja
        nixd
        nixfmt
        openssl
        tio # serial terminal
      ])
      ++ toolsets.tasks;

    # mise — runtime version manager; preferred over direnv.
    programs.mise = {
      enable = true;
      package = pkgs.unstable.mise;
      mutableSettings = true;
      enableBashIntegration = true;
      enableFishIntegration = true;
      globalConfig = {
        env = {
          "RTK_TELEMETRY_DISABLED" = "true";
        };
        settings = {
          experimental = true;
          disable_hints = [ "*" ];
          always_keep_install = false;
          idiomatic_version_file_enable_tools = [
            "node"
            "python"
            "go"
            "rust"
          ];
        };
        tools = {
          # Track newer releases for testing and migrations alongside the Nix packages.
          age = "latest"; # Post-quantum key rotation; SOPS still uses pkgs.age.
          prek = "latest";
        }
        // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
          "github:can1357/oh-my-pi" = "latest";
          "github:rtk-ai/rtk" = "latest";
        }
        // lib.optionalAttrs (config.modules.kubernetes.enable) {
          "github:home-operations/flate" = "latest";
          "github:DNSControl/dnscontrol" = "latest";
        };
      };
    };
  };
}
