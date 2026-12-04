{
  pkgs,
  config,
  lib,
  flake,
  inputs,
  ...
}:
let
  inherit (config.me) gui;
in
{
  home.file.".npmrc".text = ''
    prefix=${config.home.homeDirectory}/.npm-global
  '';

  home.sessionPath = [ "${config.home.homeDirectory}/.npm-global/bin" ];

  home.file.".pi/agent/settings.json".source =
    config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/dots/pi/settings.json";
  home.file.".pi/agent/models.json".source =
    config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/dots/pi/models.json";
  home.file.".pi/agent/extensions".source =
    config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/dots/pi/extensions";
  home.file.".agents/skills".source =
    config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/dots/pi/skills";

  home.packages =
    with pkgs;
    [
      inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.pi
      inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.opencode
      inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.paseo
      nodejs
      tera-cli
      flake.inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.qmd
    ]
    ++ lib.optionals gui.enable [
      flake.packages.${pkgs.stdenv.hostPlatform.system}.agent-browser
    ];
}
