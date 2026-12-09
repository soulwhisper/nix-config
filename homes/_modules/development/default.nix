{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}:
let
  cfg = config.modules.development;
  systemMiseTools = lib.optionals (osConfig.modules.mise.enable or false) (
    osConfig.modules.mise.systemTools or [ ]
  );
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
      ++ (with pkgs.unstable; [
        just
      ]);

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
        tools = lib.removeAttrs (
          {
            # For post-quantum key rotation; pkgs.age remains for existing SOPS workflows.
            age = "latest";
            prek = "latest";
            "github:can1357/oh-my-pi" = "latest";
            "github:rtk-ai/rtk" = "latest";
          }
          // lib.optionalAttrs (config.modules.kubernetes.enable) {
            "github:home-operations/flate" = "latest";
            "github:DNSControl/dnscontrol" = "latest";
          }
        ) systemMiseTools;
      };
    };
  };
}
