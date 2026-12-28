{ toolsets, ... }:
{
  config = {
    home.packages = toolsets.review;

    programs.delta.enable = true;
    programs.delta.enableGitIntegration = true;
    programs.gh = {
      enable = true;
      package = toolsets.programs.gh;
    };
    programs.gh-dash.enable = true;
    programs.lazygit.enable = true;
    programs.git.enable = true;
  };
}
