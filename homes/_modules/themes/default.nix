{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.themes.catppuccin;
in
{
  options.modules.themes.catppuccin = {
    flavor = lib.mkOption {
      type = lib.types.str;
      default = "mocha";
    };
  };

  config = {
    # enable catppuccin globally and preserve automatic port enrollment
    catppuccin.enable = true;
    catppuccin.autoEnable = true;
    catppuccin.flavor = cfg.flavor;
  };
}
