# Dedicated yazi (terminal file manager) configuration.
#
# Everything yazi-related lives here:
#   - programs.yazi.*  -> generated yazi.toml / keymap.toml / init.lua / plugins
#   - catppuccin.yazi  -> generated theme.toml
#
# Plugin docs:
#   duckdb     https://github.com/wylie102/duckdb.yazi
#   git        https://github.com/yazi-rs/plugins/tree/main/git.yazi
#   ouch       https://github.com/ndtoan96/ouch.yazi
#   command-palette  https://github.com/Mr-Ples/command-palette.yazi
#
# NOTE: image previews need a terminal with the kitty graphics protocol
# (kitty). Inside zellij they additionally need zellij >= 0.45 (KGP
# passthrough) AND yazi >= 26.8 (which added Zellij support).
#
# NOTE on versions: yazi and its plugin APIs moved fast across 26.x. This
# config uses the *unstable* yazi (26.9.1) so that yazi and the
# pkgs-unstable.yaziPlugins.* packages are API-matched, and patches
# duckdb.yazi for two known upstream bugs (see yazi-patches/).
{
  pkgs,
  pkgs-unstable,
  lib,
  ...
}:
let
  # duckdb.yazi is upstream-stale (written for yazi 25.x / duckdb <1.5),
  # with unfixed upstream PRs. Patch it here:
  #   - duckdb-duckdb15-lambda.patch
  #       DuckDB 1.5+ removed the `->` lambda arrow, which made previews
  #       silently fail on error (upstream PR #30)
  #   - duckdb-yazi26-column-scroll.patch
  #       restore H/L column scrolling on yazi 26.x (upstream PR #33)
  duckdb-plugin = pkgs-unstable.yaziPlugins.mkYaziPlugin {
    pname = "duckdb.yazi";
    version = "25.4.8-unstable-2025-05-29-patched";
    src = pkgs.applyPatches {
      name = "duckdb.yazi-patched";
      src = pkgs.fetchFromGitHub {
        owner = "wylie102";
        repo = "duckdb.yazi";
        rev = "3f8c8633d4b02d3099cddf9e892ca5469694ba22";
        hash = "sha256-XQM459V3HbPgXKgd9LnAIKRQOAaJPdZA/Tp91TSGHqY=";
      };
      patches = [
        ./yazi-patches/duckdb-duckdb15-lambda.patch
        ./yazi-patches/duckdb-yazi26-column-scroll.patch
      ];
    };
  };

  # Not packaged in nixpkgs, so build it from source.
  # Fuzzy-searches keybindings from keymap.toml and runs them (uses fzf).
  command-palette = pkgs.yaziPlugins.mkYaziPlugin {
    pname = "command-palette.yazi";
    version = "unstable-2025-07-08";
    src = pkgs.fetchFromGitHub {
      owner = "Mr-Ples";
      repo = "command-palette.yazi";
      rev = "e5e61057381e2642d36ba5b9a4977c8196bc1791";
      hash = "sha256-Mt1q05YgexMyHpy8qQ778jBny9f7XrftDZXjzONZVxg=";
    };
  };
in
{
  catppuccin.yazi.enable = true;

  programs.yazi = {
    enable = true;
    # unstable: needed for zellij image previews (yazi >= 26.8 added
    # Zellij support; 26.5.x predates it and falls back to chafa art)
    package = pkgs-unstable.yazi;
    shellWrapperName = "yy";
    enableBashIntegration = true;
    enableFishIntegration = true;

    # Tools that yazi or its plugins shell out to; added to yazi's PATH.
    extraPackages = with pkgs; [
      duckdb # duckdb.yazi data file previews
      glow # glow.yazi markdown previews
      ouch # ouch.yazi archive preview/compression
      fzf # command-palette fuzzy search
      fd # yazi search / flat view
      bat
      jq
    ];

    settings = {
      mgr = {
        ratio = [
          1
          3
          4
        ];
        sort_by = "natural";
        sort_dir_first = true;
        # File sizes on the right; git.yazi adds status signs alongside.
        linemode = "size";
        scrolloff = 5;
      };

      preview = {
        wrap = "yes";
        # Nicer image downscaling; kitty supports real image previews via
        # the kitty graphics protocol, also through zellij >= 0.45.
        image_filter = "lanczos3";
        max_width = 1500;
        max_height = 1500;
      };

      opener = {
        duckdb = [
          {
            run = "duckdb %s";
            block = true;
            desc = "Open in duckdb";
          }
        ];
        extract = [
          {
            run = "ouch d -y \"$@\"";
            desc = "Extract here with ouch";
            for = "unix";
          }
        ];
      };

      open = {
        # open .db/.duckdb files in the duckdb CLI instead of xdg-open
        prepend_rules = [
          {
            url = "*.{db,duckdb}";
            use = "duckdb";
          }
        ];
      };

      plugin = {
        # git.yazi: fetch git status for the file list
        prepend_fetchers = [
          {
            url = "*";
            run = "git";
            group = "git";
          }
          {
            url = "*/";
            run = "git";
            group = "git";
          }
        ];

        # ouch.yazi: preview archive contents
        prepend_previewers = [
          {
            mime = "application/*zip";
            run = "ouch";
          }
          {
            mime = "application/x-tar";
            run = "ouch";
          }
          {
            mime = "application/x-bzip2";
            run = "ouch";
          }
          {
            mime = "application/x-7z-compressed";
            run = "ouch";
          }
          {
            mime = "application/x-rar";
            run = "ouch";
          }
          {
            mime = "application/vnd.rar";
            run = "ouch";
          }
          {
            mime = "application/x-xz";
            run = "ouch";
          }
          {
            mime = "application/xz";
            run = "ouch";
          }
          {
            mime = "application/x-zstd";
            run = "ouch";
          }
          {
            mime = "application/zstd";
            run = "ouch";
          }
          {
            mime = "application/java-archive";
            run = "ouch";
          }

          # typst: yazi's built-in syntect highlighting has no typst syntax
          # (it's compiled into the binary), so pipe bat, which bundles one
          # ("ansi" theme uses the terminal palette, i.e. catppuccin)
          {
            url = "*.typ";
            run = "piper -- bat --color=always --style=plain --theme=ansi";
          }

          # duckdb.yazi: table/summary previews of data files
          {
            url = "*.csv";
            run = "duckdb";
          }
          {
            url = "*.tsv";
            run = "duckdb";
          }
          {
            url = "*.json";
            run = "duckdb";
          }
          {
            url = "*.parquet";
            run = "duckdb";
          }
          {
            url = "*.xlsx";
            run = "duckdb";
          }
          {
            url = "*.db";
            run = "duckdb";
          }
          {
            url = "*.duckdb";
            run = "duckdb";
          }
        ];

        # duckdb.yazi preloading
        prepend_preloaders = [
          {
            url = "*.csv";
            run = "duckdb";
          }
          {
            url = "*.tsv";
            run = "duckdb";
          }
          {
            url = "*.json";
            run = "duckdb";
          }
          {
            url = "*.parquet";
            run = "duckdb";
          }
          {
            url = "*.xlsx";
            run = "duckdb";
          }
        ];
      };
    };

    plugins = {
      command-palette = command-palette;

      duckdb = {
        package = duckdb-plugin;
        setup = true;
        settings = {
          # "standard" shows the data as a table; K at the top of a file
          # toggles the "summarized" column-stats view.
          mode = "standard";
          row_id = "dynamic";
        };
      };

      full-border = {
        package = pkgs-unstable.yaziPlugins.full-border;
        setup = true;
        settings = {
          type = lib.generators.mkLuaInline "ui.Border.ROUNDED";
        };
      };

      git = {
        package = pkgs-unstable.yaziPlugins.git;
        setup = true;
      };

      jump-to-char = pkgs-unstable.yaziPlugins.jump-to-char;
      ouch = pkgs-unstable.yaziPlugins.ouch;
      piper = pkgs-unstable.yaziPlugins.piper;
      smart-enter = pkgs-unstable.yaziPlugins.smart-enter;
      smart-paste = pkgs-unstable.yaziPlugins.smart-paste;
      smart-filter = pkgs-unstable.yaziPlugins.smart-filter;
      toggle-pane = pkgs-unstable.yaziPlugins.toggle-pane;
    };

    keymap = {
      mgr.prepend_keymap = [
        # Discoverability
        {
          on = "`";
          run = "plugin command-palette";
          desc = "Command palette (fuzzy keybind search)";
        }

        # Smarter open/enter/paste/filter
        {
          on = "l";
          run = "plugin smart-enter";
          desc = "Enter directory or open file";
        }
        {
          on = "o";
          run = "plugin smart-enter";
          desc = "Enter directory or open file";
        }
        {
          on = "p";
          run = "plugin smart-paste";
          desc = "Paste into hovered directory";
        }
        {
          on = "F";
          run = "plugin smart-filter";
          desc = "Smart filter";
        }

        # Navigation
        {
          on = "f";
          run = "plugin jump-to-char";
          desc = "Jump to file by first char";
        }

        # Panes
        {
          on = "T";
          run = "plugin toggle-pane max-preview";
          desc = "Maximize or restore preview";
        }

        # duckdb.yazi: scroll columns horizontally
        # (yazi 26.x needs `--` so `-1`/`+1` aren't parsed as flags)
        {
          on = "H";
          run = "plugin duckdb -- -1";
          desc = "Duckdb: scroll one column left";
        }
        {
          on = "L";
          run = "plugin duckdb -- +1";
          desc = "Duckdb: scroll one column right";
        }

        # Compression
        {
          on = "C";
          run = "plugin ouch";
          desc = "Compress with ouch";
        }
      ];
    };
  };
}
