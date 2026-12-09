{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.mise;
  toml = pkgs.formats.toml { };
in
{
  options.modules.mise = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      example = false;
      description = "Whether to configure system-wide Mise tools.";
    };

    systemTools = lib.mkOption {
      type = lib.types.listOf lib.types.nonEmptyStr;
      default = [
        "antigravity-cli"
        "github:can1357/oh-my-pi"
        "github:rtk-ai/rtk"
      ];
      description = "Tools selected at the latest version in the system-wide Mise configuration.";
    };
  };

  config = lib.mkIf cfg.enable {
    # Install these separately with `mise install --system`; activation stays offline.
    environment.etc."mise/config.toml".source = toml.generate "mise-system-config.toml" {
      tools = lib.genAttrs cfg.systemTools (_: "latest");
    };
    systemd.tmpfiles.rules = [
      "d /usr/local/share/mise 0755 root root - -"
    ];
  };
}
