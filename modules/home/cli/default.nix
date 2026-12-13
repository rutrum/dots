{
  pkgs,
  config,
  pkgs-unstable,
  flake,
  ...
}:
{
  imports = [
    ./shell.nix
    ./starship.nix
    ./neovim.nix
    ./git.nix
    ./agents.nix
    ./yazi.nix
  ];

  catppuccin = {
    btop.enable = true;
    eza.enable = true;
    zellij.enable = true;
  };

  programs = {
    dircolors.enable = true;

    # todo: read more about how to set this up
    # https://github.com/nix-community/nix-index
    nix-index = {
      enable = true;
      enableFishIntegration = true;
      enableBashIntegration = true;
    };

    eza = {
      enable = true;
      enableFishIntegration = true;
      enableBashIntegration = true;
    };

    btop = {
      enable = true;
    };

    pay-respects = {
      enable = true;
      enableBashIntegration = true;
      enableFishIntegration = true;
    };

    direnv = {
      enable = true;
      enableBashIntegration = true;
      nix-direnv.enable = true;
      silent = true;
    };

    zoxide = {
      enable = true;
      enableBashIntegration = true;
      enableFishIntegration = true;
    };

    zellij = {
      enable = true;
      settings = {
        show_startup_tips = false;
      };
    };

    atuin = {
      enable = true;
      enableBashIntegration = true;
      enableFishIntegration = true;
    };
  };

  home.packages = with pkgs; [
    just

    # compression
    ouch # all-in-one compression utility
    unzip

    # file system
    gdu # tui to explore directory sizes
    tree
    fd

    # RIIR
    ripgrep
    bat
    typos # source code spell checker

    # encryption
    age
    sops

    # disks
    ncdu
    dust

    # data processing
    jq # traverse json
    pandoc # document conversion
    duckdb

    tealdeer
    fzf
    watchexec
    pkgs-unstable.yt-dlp
    fastfetch
    trash-cli
    wget
    cmus
    uv
    bun
    mediainfo
    csvlens # csv tui
    slumber # rest client
    gh # GitHub CLI

    # misc
    appimage-run
    distrobox
    pdftk

    # networking
    dig
    lftp # ftps client
    lynx # terminal browser for xdg-open

    # nix
    nix-tree # look at nix package dependencies

    # vikunja cli
    flake.packages.${pkgs.stdenv.hostPlatform.system}.vja
  ];
}
