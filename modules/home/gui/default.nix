{
  pkgs,
  lib,
  config,
  ...
}:
{
  imports = [
    ./ide.nix
    ./browser.nix
  ];

  options.me = {
    gui.enable = lib.mkEnableOption "gui";
    gaming.enable = lib.mkEnableOption "gaming";
  };

  config = lib.mkIf config.me.gui.enable (
    lib.mkMerge [
      {
        fonts.fontconfig.enable = true;

        home.packages = with pkgs; [
          font-manager
          vscodium
          localsend
          zathura
          vlc
          anki-bin
          sxiv

          # fonts
          nerd-fonts.iosevka
          nerd-fonts.iosevka-term
          nerd-fonts.iosevka-term-slab
          noto-fonts-color-emoji
        ];

        catppuccin.kitty.enable = true;
        programs.kitty = {
          enable = true;
          font = {
            name = "Iosevka Nerd Font";
            size = 11.5;
          };
          settings = {
            background_opacity = 0.85;
            window_padding_width = 12;
            confirm_os_window_close = 0;
            # show >= as two glyphs, not the combined ligature
            disable_ligatures = "always";
          };
        };

        # make kitty the default terminal for tools honoring the
        # xdg-terminal-exec spec, and the terminal:// scheme
        xdg.terminal-exec = {
          enable = true;
          settings.default = [ "kitty.desktop" ];
        };
        # Force it: a stale copy (e.g. left by GNOME) otherwise aborts
        # activation with "Existing file ... would be clobbered".
        xdg.configFile."xdg-terminals.list".force = true;
        xdg.mimeApps.defaultApplications."x-scheme-handler/terminal" = "kitty.desktop";
      }

      # gaming module
      (lib.mkIf config.me.gaming.enable {
        home.packages = with pkgs; [
          supertuxkart
          mindustry
          xonotic
          lumafly # hallow knight mod manager
          prismlauncher # minecraft launcher
          javaPackages.compiler.temurin-bin.jre-25
          airshipper # game launcher for veloren
          archipelago # utilities for archipelago servers
          (retroarch.withCores (
            cores: with cores; [
              mupen64plus # n64
              nestopia # nes
              mgba # game boy advance
              melonds # ds
              dolphin # gamecube
              dosbox-pure # dos + windows 3.x
            ]
          ))
        ];

        services.flatpak.packages = [
          "flathub:app/info.beyondallreason.bar//stable"
        ];
      })
    ]
  );
}
