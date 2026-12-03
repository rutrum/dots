{ inputs, ... }:
{
  # Hold these packages on their current major while the rest of the system
  # moves to 26.11. Each one carries a one-way data migration, so it gets its
  # own commit later. Remove the pin as each migration lands.
  nixpkgs.overlays = [
    (inputs.multiverse.lib.pinOverlay {
      config.allowUnfree = true;
      pins = {
        paperless-ngx = "2.20.15";
        jellyfin = "10.11.11";
        # 26.11 renamed the package: services.forgejo now defaults to
        # pkgs.forgejo-lts, while pkgs.forgejo tracks the 17.x line.
        forgejo-lts = "15.0.10";
      };
    })
  ];
}
