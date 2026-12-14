# Personal storage tiers on rumnas (see modules/nixos/storage.nix for
# tier semantics).
#
# rumnas is the vault host: canonical copies of guard and keep live here on
# the RAID array. guard/ is swept into BorgBase by the cloud borg job
# (hosts/rumnas/borg.nix); rumtower's guard lands in guard/rumtower via
# syncthing (trash-can versioning buffers deletions for 30 days).
{ config, inputs, ... }:
{
  imports = [ inputs.self.nixosModules.storage ];

  storage = {
    # Canonical home of the tiers: the RAID array.
    root = "/mnt/raid/homes/rutrum";

    tiers = {
      guard.datasets = {
        # Landing zone for rumtower's guard tier. Undeclared => private and
        # covered by the cloud job like everything else.
        # rumtower = { };
      };

      keep = { };
      mirror = { };
      test = { };
    };

    sync = {
      enable = true;
      tier = "guard";
      path = "/mnt/raid/homes/rutrum/guard/rumtower";
      # Only the workstation sends guard here; nothing else in the mesh.
      peers = [ "rumtower" ];
      versioning = true; # trash-can: deletions survive 30 days
    };
  };

  # Cloud job sweeps the guard tier root -- new datasets are covered
  # automatically (hosts/rumnas/borg.nix).
}
