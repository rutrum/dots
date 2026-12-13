{ pkgs, ... }:
pkgs.mkShell {
  name = "dots";
  buildInputs = with pkgs; [
    sops
    nixfmt
    ast-grep
    # git hooks are configured declaratively in prek.toml
    prek
  ];
}
