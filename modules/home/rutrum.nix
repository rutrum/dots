{
  config,
  pkgs,
  inputs,
  lib,
  flake,
  ...
}:
{
  imports = [
    inputs.flatpaks.homeModules.default
    inputs.nixvim.homeModules.nixvim
    inputs.catppuccin.homeModules.catppuccin
    inputs.nix-fonts.homeModules.default

    ./cli
    ./gui

    {
      _module.args.pkgs-unstable = import inputs.nixpkgs-unstable {
        system = pkgs.stdenv.hostPlatform.system;
        config.allowUnfree = true;
      };
    }
  ];

  config = {
    # Home Manager needs a bit of information about you and the
    # paths it should manage.
    home = {
      username = "rutrum";
      homeDirectory = "/home/rutrum";

      shell.enableFishIntegration = true;
    };

    services = {
      # flatpak stuff: https://github.com/GermanBread/declarative-flatpak/blob/dev/docs/definition.md
      flatpak = {
        enable = true;
        runWithoutGui = false;
        remotes = {
          "flathub" = "https://dl.flathub.org/repo/flathub.flatpakrepo";
          "flathub-beta" = "https://dl.flathub.org/beta-repo/flathub-beta.flatpakrepo";
        };
      };
    };

    catppuccin = {
      enable = true;
      autoEnable = false;
      flavor = "mocha";
    };

    nix-fonts = {
      enable = true;
      googleFonts = [
        {
          name = "tiny5";
          sha256 = "sha256-Mnpm8U0WTNvCBwe9H7dmsuMojNye7lHFQRWMJAlQJyM=";
        }
      ];
      dafont = [
        {
          name = "texas_tango";
          sha256 = "sha256-FaeVTLLGRysyzp1M5sleKHCBcsl58f+IzaNR9ZUMNKE=";
        }
      ];
    };

    xdg.userDirs = {
      enable = true;
      createDirectories = true;
      setSessionVariables = true;

      desktop = "${config.home.homeDirectory}/desktop";
      documents = null;
      download = "${config.home.homeDirectory}/downloads";
      music = "${config.home.homeDirectory}/music";
      pictures = null;
      publicShare = null;
      templates = null;
      videos = null;
    };

    programs = {
      home-manager.enable = true;

      ssh = {
        enable = true;
        # Opt out of deprecated default config behavior
        enableDefaultConfig = false;
      };

      nh = {
        enable = true;
        flake = "/home/rutrum/dots";
      };
    };

    # TODO: these should probably all be in cli/default
    home.packages = with pkgs; [
      appimage-run
      distrobox
      pdftk

      # networking
      dig
      #dnsutils
      lftp # ftps client
      lynx # terminal browser for xdg-open

      # nix
      nix-tree # look at nix package dependencies

      # vikunja
      flake.packages.${pkgs.stdenv.hostPlatform.system}.vja

      # fonts
      nerd-fonts.iosevka
      nerd-fonts.iosevka-term
      nerd-fonts.iosevka-term-slab
      noto-fonts-color-emoji
    ];

    # TODO: this should be removed
    # This value determines the Home Manager release that your
    # configuration is compatible with. This helps avoid breakage
    # when a new Home Manager release introduces backwards
    # incompatible changes.
    #
    # You can update Home Manager without changing this value. See
    # the Home Manager release notes for a list of state version
    # changes in each release.
    home.stateVersion = "23.05";
  };
}
