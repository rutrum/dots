{ pkgs, ... }:
pkgs.mkShell {
  name = "dots";
  buildInputs = with pkgs; [
    sops
    nixfmt
    # git hooks are configured declaratively in prek.toml
    prek
  ];
}
