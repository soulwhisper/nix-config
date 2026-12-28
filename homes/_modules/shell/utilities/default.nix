{
  pkgs,
  toolsets,
  ...
}:
{
  config = {
    home.packages =
      (with pkgs; [
        any-nix-shell
        btop # replace glances
        dust # replace du
        doggo
        gum
        iperf
        lnav # less for logfile
        lsof # replace netstat/ss
        nixos-rebuild
        nvd
        procs # modern ps
        trippy # modern traceroute and ping
        wget
      ])
      ++ toolsets.utilities;

    # bat
    programs.bat = {
      enable = true;
      config = {
        pager = "never";
        style = "plain";
      };
    };

    # eza
    programs.eza = {
      enable = true;
      extraOptions = [
        "--group"
        "--group-directories-first"
        "--total-size"
      ];
    };

    # fd
    programs.fd = {
      enable = true;
      package = toolsets.programs.fd;
      hidden = true;
      extraOptions = [
        "--no-ignore"
        "--absolute-path"
      ];
    };

    # fzf
    programs.fzf = {
      enable = true;
      package = pkgs.unstable.fzf;
      changeDirWidget.command = "fd --type d"; # alt + c
      changeDirWidget.options = [
        "--height=40%"
        "--preview 'eza --color=always --follow-symlinks --tree {} | head -200'"
      ];
      defaultCommand = "fd --type f";
      defaultOptions = [
        "--layout=reverse"
        "--height=100%"
        "--style=full"
        "--preview 'bat --color=always {}'"
      ];
      fileWidget.command = "fd --type f"; # ctrl + t
      fileWidget.options = [
        "--height=40%"
        "--preview 'bat --color=always {}'"
      ];
      # Atuin owns Ctrl-R.
      historyWidget.command = "";
    };

    # ripgrep
    programs.ripgrep = {
      enable = true;
      package = toolsets.programs.ripgrep;
      arguments = [
        "--colors=line:style:bold"
        "--max-columns-preview"
      ];
    };

    # tealdeer
    programs.tealdeer = {
      enable = true;
      enableAutoUpdates = false;
      settings.display.use_pager = true;
    };

    # yazi
    programs.yazi = {
      enable = true;
      enableFishIntegration = true;
      shellWrapperName = "yy";
      settings = {
        manager = {
          show_hidden = true;
          sort_dir_first = true;
        };
      };
    };

    # zoxide
    programs.zoxide = {
      enable = true;
      enableFishIntegration = true;
    };

    # zellij bugs ref:https://github.com/zellij-org/zellij/issues/4024
    # fixed since v0.43.1, replace tmux
    # disable autoStart / shellExit for log scrolling
    # bindings check:https://github.com/ghostty-org/ghostty/discussions/3740
    xdg.configFile."zellij/config.kdl".source = ./zellij.kdl;
    programs.zellij = {
      enable = true;
      enableBashIntegration = false;
      enableFishIntegration = false;
      attachExistingSession = false;
      exitShellOnExit = false;
    };

    # fish alias
    programs.fish.shellAliases = {
      cat = "bat";
      dig = "doggo";
      find = "fd";
      grep = "rg";
      top = "btop";
    };
  };
}
