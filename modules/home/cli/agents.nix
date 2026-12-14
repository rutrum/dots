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

  # No python on this system; agents (and humans) reaching for `python`
  # get uv's ephemeral environment instead, so stdlib scripts just work
  # and project dirs use their own venv. pip can't be made to work (there
  # is no persistent env for it to install into), so it fails with a hint
  # agents self-correct from. Real scripts, not aliases, so non-interactive
  # agent shells see them too.
  pythonViaUv = pkgs.writeShellScriptBin "python" ''
    exec ${pkgs.uv}/bin/uv run --quiet python "$@"
  '';
  python3ViaUv = pkgs.writeShellScriptBin "python3" ''
    exec ${pkgs.uv}/bin/uv run --quiet python "$@"
  '';
  pipHint =
    msg:
    pkgs.writeShellScriptBin msg ''
      echo "${msg}: not available on this system. To run python with dependencies, use:" >&2
      echo "  uv run --with <packages> python <script>" >&2
      echo "(or in a project: uv init && uv add <packages>, then uv run python ...)" >&2
      exit 1
    '';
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
      flake.inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.pi
      flake.inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.opencode
      nodejs
      tera-cli
      flake.inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.qmd
      pythonViaUv
      python3ViaUv
      (pipHint "pip")
      (pipHint "pip3")
    ]
    ++ lib.optionals gui.enable [
      flake.packages.${pkgs.stdenv.hostPlatform.system}.agent-browser
    ];
}
