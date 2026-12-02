{ pkgs, ... }:
pkgs.python3Packages.buildPythonApplication rec {
  pname = "vja";
  version = "6.1.1";
  pyproject = true;

  src = pkgs.fetchPypi {
    inherit pname version;
    hash = "sha256-em2Az6l+qEhXj67rBk5udp5TsDgh8dA/Hg1iWYqgyRI=";
  };

  build-system = [ pkgs.python3Packages.setuptools ];

  dependencies = with pkgs.python3Packages; [
    click
    click-aliases
    parsedatetime
    pyjwt
    python-dateutil
    requests
  ];

  # nixpkgs has click-aliases 1.0.6; vja asks for >=1.0.7 but only uses
  # ClickAliasedGroup, which 1.0.6 already provides.
  pythonRelaxDeps = [ "click-aliases" ];

  pythonImportsCheck = [ "vja" ];

  meta = {
    description = "A simple CLI for Vikunja task manager";
    homepage = "https://github.com/ce72/vja";
    license = pkgs.lib.licenses.gpl3Plus;
    mainProgram = "vja";
  };
}
