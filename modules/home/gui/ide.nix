{
  pkgs,
  lib,
  config,
  pkgs-unstable,
  ...
}:
{
  config = lib.mkIf config.me.gui.enable {
    programs = {
      zed-editor = {
        enable = true;
        package = pkgs-unstable.zed-editor;
        extensions = [
          "nix"
          "justfile"
          "toml"
          "catppuccin"
          "typst"
          "html"
        ];
      };
    };
  };
}
