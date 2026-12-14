# Personal storage tiers on rumtower (see modules/nixos/storage.nix
# for tier semantics).
#
# rumtower is the workstation: working copies live here, canonical copies
# live on rumnas. So guard is the tier that syncs to rumnas (which backs
# it up locally and to BorgBase); keep is backed up to rumnas by borg
# (hosts/rumtower/backup.nix); mirror and test carry no backup guarantees.
{ config, inputs, ... }:
{
  imports = [ inputs.self.nixosModules.storage ];

  storage = {
    # All four tiers live on the big disk; the home dir is tool state.
    root = "/mnt/barracuda";

    tiers = {
      guard = {
        # Synced to rumnas/guard/rumtower via syncthing, then offsite.
        datasets = {
          # Sparse registry: only datasets that DEVIATE from the tier
          # defaults. Everything else (taxes, wedding, health, ...) is
          # undeclared and fully covered -- private, synced, offsite
          # -- by construction.
        };
      };

      keep = { };
      mirror = { };
      test = { };
    };

    sync = {
      enable = true;
      tier = "guard";
      # Guard is private: share only with the vault host, not the whole
      # mesh (phone, laptop).
      peers = [ "rumnas" ];
      # versioning stays OFF here; this is the sending host.
    };
  };

}
