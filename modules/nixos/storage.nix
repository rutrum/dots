# Personal storage tiers.
#
# Four tiers. Each tier answers one question: "who makes this file durable
# if the disk dies tonight?" Tier names double as verbs:
#
#   guard : 3 copies, 2 media. Local backup + encrypted offsite.
#           "If every disk I own died tonight, would I grieve?"
#           Synced via syncthing to rumnas, then to BorgBase (encrypted).
#   keep  : 2 copies, 1 site. Local backup only.
#           "Annoying to lose -- or can't/shouldn't go to the cloud."
#   mirror: no guarantee from my stack; the canonical copy lives
#           elsewhere (git remote, syncthing set, the other host, a
#           self-hosted service). "Who else already has the real copy?"
#   test  : nothing. Local only. "Am I okay never seeing this again?"
#           Default landing zone for new, unsorted content.
#
# Datasets are the second-level directories (e.g. guard/taxes/). Declare a
# dataset ONLY to attach grants that deviate from the defaults (default
# ACLs, so files created later inherit them). Undeclared datasets are fine:
# backup jobs point at tier roots, so a new dataset is covered by
# construction with zero config changes.
#
# The tier tree's base location defaults to the owner's home directory;
# override per host, or per tier (e.g. to put a tier on another disk).
# Datasets live inside their tier's disk; they are never split across
# disks.
#
# Sync: when storage.sync is enabled, one tier is replicated between hosts
# via syncthing (typically guard: rumtower/guard -> rumnas/guard/rumtower).
# Syncthing is NOT a backup -- it delivers the bytes to the host whose borg
# jobs perform the real backups. Enable versioning on the RECEIVING host
# only: syncthing propagates deletions within seconds, which would
# otherwise beat the nightly borg to a fat-fingered rm.
{
  config,
  lib,
  ...
}:
let
  inherit (lib) mkOption mkEnableOption types;

  cfg = config.storage;

  tierNames = [
    "guard"
    "keep"
    "mirror"
    "test"
  ];

  # Resolve a tier's directory: a per-tier override IS the tier directory;
  # otherwise the tier lives at <base>/<tier>, where base is the host-wide
  # default or the owner's home directory.
  tierRoot =
    name:
    let
      override =
        if cfg.tiers ? ${name} && cfg.tiers.${name}.root != null then
          toString cfg.tiers.${name}.root
        else
          null;
      base = if cfg.root != null then toString cfg.root else config.users.users.${cfg.owner}.home;
    in
    if override != null then override else base + "/${name}";

  grantMode = types.enum [
    "r"
    "rw"
  ];

  # The directory shared over syncthing when sync is enabled.
  syncPath = if cfg.sync.path != null then toString cfg.sync.path else tierRoot cfg.sync.tier;
in
{
  options.storage = {
    owner = mkOption {
      type = types.str;
      default = "rutrum";
      description = "User that owns the tier trees and datasets.";
    };

    root = mkOption {
      type = types.nullOr types.path;
      default = null;
      description = ''
        Base location of the tier directories. Defaults to the owner's home
        directory. Override per host (e.g. /mnt/raid/homes/rutrum).
      '';
    };

    tiers = mkOption {
      type = types.attrsOf (
        types.submodule {
          options = {
            root = mkOption {
              type = types.nullOr types.path;
              default = null;
              description = ''
                Base directory of this tier. Defaults to
                {option}`storage.root`, which itself defaults to the
                owner's home directory.
              '';
            };

            datasets = mkOption {
              type = types.attrsOf (
                types.submodule {
                  options = {
                    grants = mkOption {
                      type = types.attrsOf grantMode;
                      default = { };
                      example = {
                        agent = "rw";
                        jellyfin = "r";
                      };
                      description = ''
                        Extra principals and what they may do inside this
                        dataset, applied as default ACLs on the dataset
                        directory so files created later inherit them.
                        `r` is read/traverse, `rw` is read/write/traverse.
                      '';
                    };
                  };
                }
              );
              default = { };
              description = ''
                Datasets that deviate from the tier defaults. Declaring a
                dataset is only necessary to attach grants; undeclared
                datasets are fine and inherit everything from the tier.
              '';
            };
          };
        }
      );
      default = { };
      description = "Tier configuration. See the module header for semantics.";
    };

    sync = mkOption {
      description = ''
        Syncthing replication of one tier between hosts (typically guard:
        rumtower/guard -> rumnas/guard/rumtower). See the module header.
      '';
      type = types.submodule {
        options = {
          enable = mkEnableOption "tier replication via syncthing";
          # NOTE: the shared path must be a tier directory (or inside one).
          # An assert below rejects paths that contain tier directories --
          # sharing e.g. the storage root would replicate the entire
          # tier tree to the peer.
          tier = mkOption {
            type = types.enum tierNames;
            default = "guard";
          };
          folderName = mkOption {
            type = types.str;
            default = "rutrum-guard";
            description = "Syncthing folder label shared by both peers.";
          };
          path = mkOption {
            type = types.nullOr types.path;
            default = null;
            description = ''
              Local directory to share. Defaults to the tier root. Set on
              the receiving host to land remote data in a subdirectory
              (e.g. guard/rumtower on rumnas). An undeclared landing
              directory is fine; it is just not in the registry.
            '';
          };
          versioning = mkEnableOption "trash-can versioning (enable on the receiving host)";
          peers = mkOption {
            type = types.listOf types.str;
            default = [ ];
            example = [ "rumnas" ];
            description = ''
              Hostnames (keys of services.syncthing.settings.devices) to
              share the synced tier with. Empty means every other device in
              the mesh -- convenient for a folder like notes, but usually
              too broad for a private tier: guard should name its vault
              host explicitly rather than offer itself to every phone and
              laptop in the mesh.
            '';
          };
        };
      };
      default = { };
    };

    paths = mkOption {
      type = types.attrsOf (
        types.submodule {
          options = {
            root = mkOption {
              type = types.str;
              readOnly = true;
            };
            datasets = mkOption {
              type = types.attrsOf types.str;
              readOnly = true;
            };
          };
        }
      );
      readOnly = true;
      description = ''
        Concrete paths for host wiring (symlinks, borg jobs) without string
        building: storage.paths.<tier>.root, storage.paths.<tier>.datasets.<name>.
      '';
    };
  };

  config = lib.mkIf (cfg.tiers != { }) {
    # Safety: the syncthing folder path must never be an ancestor of a tier
    # directory (that would sync whole tiers -- or the whole disk -- to the
    # peer). It must be a tier directory itself, or nested inside one.
    assertions = lib.mkIf cfg.sync.enable [
      {
        assertion =
          lib.filter (tier: lib.hasPrefix (syncPath + "/") (tierRoot tier)) (lib.attrNames cfg.tiers) == [ ];
        message = ''
          storage.sync path (${syncPath}) contains tier directories: it would
          replicate them wholesale to the syncthing peer. Point sync.path at
          a single tier directory (or a dataset inside one) instead.
        '';
      }
      {
        assertion =
          cfg.sync.peers == [ ]
          || lib.all (
            p: p != config.networking.hostName && builtins.hasAttr p config.services.syncthing.settings.devices
          ) cfg.sync.peers;
        message = ''
          storage.sync.peers must name known syncthing devices (keys of
          services.syncthing.settings.devices) and must not list this host
          (${config.networking.hostName}). Got: ${lib.concatStringsSep ", " cfg.sync.peers}.
        '';
      }
    ];
    # Tier roots and datasets always exist and are private to the owner.
    # Grants are applied by the activation script below; tmpfiles only
    # guarantees existence and private ownership. Directories are created
    # at boot and on daemon-reload.
    systemd.tmpfiles.rules = lib.concatMap (
      tier:
      [ "d ${tierRoot tier} 0700 ${cfg.owner} users - -" ]
      ++ map (name: "d ${tierRoot tier}/${name} 0700 ${cfg.owner} users - -") (
        lib.attrNames cfg.tiers.${tier}.datasets
      )
    ) (lib.attrNames cfg.tiers);

    # Drift check: catch a declared dataset that exists and is not a
    # directory (leftover file, or a dataset moved without updating nix).
    system.activationScripts.storageChecks.text = lib.concatMapStrings (
      tier:
      lib.concatMapStrings (
        name:
        let
          dir = "${tierRoot tier}/${name}";
        in
        ''
          if [ -e ${dir} ] && [ ! -d ${dir} ]; then
            echo "storage: ${dir} is declared as dataset '${tier}/${name}' but exists and is not a directory" >&2
            exit 1
          fi
        ''
      ) (lib.attrNames cfg.tiers.${tier}.datasets)
    ) (lib.attrNames cfg.tiers);

    # Default ACLs for declared grants. setfacl -d sets the *default* ACL
    # so files and directories created inside the dataset inherit the
    # grant forever. Unknown principals degrade to a warning: grants for
    # users that do not exist yet (e.g. a future agent user) start
    # working the moment the user does.
    system.activationScripts.storageGrants.text = lib.concatMapStrings (
      tier:
      lib.concatMapStrings (
        name:
        let
          grants = cfg.tiers.${tier}.datasets.${name}.grants;
          dir = "${tierRoot tier}/${name}";
        in
        lib.concatMapStrings (
          principal:
          let
            perms = if grants.${principal} == "r" then "r-x" else "rwx";
          in
          ''
            setfacl -m u:${principal}:${perms} ${dir} || echo "WARNING: no such user ${principal} for ${dir}"
            setfacl -d -m u:${principal}:${perms} ${dir} || true
          ''
        ) (lib.attrNames grants)
      ) (lib.attrNames cfg.tiers.${tier}.datasets)
    ) (lib.attrNames cfg.tiers);

    # Syncthing replication of one tier (see module header).
    services.syncthing.settings.folders = lib.mkIf cfg.sync.enable {
      ${cfg.sync.folderName} = {
        enable = true;
        path = if cfg.sync.path != null then toString cfg.sync.path else tierRoot cfg.sync.tier;
        type = "sendreceive";
        fsWatcherEnabled = true;
        # Peers are hostnames; nixpkgs resolves each to its device ID via
        # settings.devices. Empty peers = the whole mesh (minus self).
        devices =
          if cfg.sync.peers != [ ] then
            cfg.sync.peers
          else
            lib.filter (d: d != config.networking.hostName) (
              lib.attrNames config.services.syncthing.settings.devices
            );
        versioning = lib.mkIf cfg.sync.versioning {
          type = "trashcan";
          params.cleanoutDays = "30";
        };
      };
    };

    # Concrete path exposure, filled from the tier roots:
    storage.paths = lib.mapAttrs (tier: _: {
      root = tierRoot tier;
      datasets = lib.mapAttrs (dataset: _: "${tierRoot tier}/${dataset}") (
        cfg.tiers.${tier}.datasets or { }
      );
    }) cfg.tiers;
  };
}
