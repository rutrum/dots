# Backup job: rumtower -> rumnas raid. Covers personal data on /mnt/barracuda
# and in $HOME. Repo lives outside the homes share so it can't be deleted
# through the SMB mount.
{
  config,
  pkgs,
  ...
}:
let
  # Where backup repos live on this host. The immich repo that rumnas
  # pushes here sits under it.
  backupDir = "/mnt/barracuda/backup";
  # Repo root on rumnas (matches backupDir in hosts/rumnas/borg.nix).
  # The rumtower->rumnas repo lives there.
  rumnasBackupDir = "/mnt/raid/backups";
in
{
  imports = [ ../../modules/nixos/borg.nix ];

  # rumnas's outgoing jobs (immich -> here) connect as borg@rumtower.
  # This authorizes rumnas's borg account key, restricted to serving the
  # immich repo so the key can't be used for anything else.
  users.users.borg.openssh.authorizedKeys.keys = [
    "command=\"borg serve --restrict-to-path ${backupDir}/immich\",restrict ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIC3f2My8g/daPUauoxNEayLRhhnOeAgl+/p4VN/Kd8Ri rutrum@rumnas"
  ];

  services.borgbackup.jobs.rumtower-to-rumnas = {
    paths = [
      "/mnt/barracuda/notes"
      "/mnt/barracuda/obs"
      # Possibly a stale twin of /mnt/raid/services/paperless.
      "/mnt/barracuda/paperless"
      "/mnt/barracuda/calibre"
      "/mnt/barracuda/books"
      "/mnt/barracuda/lilly"
      "/mnt/barracuda/misc"
      "/mnt/barracuda/beets.db"
      "/mnt/barracuda/data"
      "/home/rutrum/recovered-data"
      # 58G; rumnas also has daves_items (25G) -- canonical copy undecided.
      "/home/rutrum/Dave's Items 2020-04-11 ALL"
      "/home/rutrum/kobo_backup"
      "/home/rutrum/JoplinBackup"
      "/home/rutrum/Zotero"
      "/home/rutrum/collections.grist"
      "/home/rutrum/modeling"
      "/home/rutrum/Documents"
      "/home/rutrum/Screenshots"
      "/home/rutrum/access.md"
    ]
    ++ [
      # Storage tiers (modules/nixos/storage.nix): tier roots, never
      # dataset lists -- new datasets are covered by construction. The
      # paths above disappear as data migrates into the tiers.
      #
      # keep only. guard is not backed up from this host: rumtower/guard
      # syncs to rumnas/guard, and it is the vault copy on rumnas that
      # gets backed up (to rumtower's disk, and to BorgBase).
      config.storage.paths.keep.root
    ];
    patterns = [
      "- **/.direnv"
      "- **/.Trash-*"
    ];
    compression = "auto,lzma";
    startAt = "daily";
    user = "borg";
    doInit = true;
    repo = "ssh://borg@rumnas${rumnasBackupDir}/rumtower";
    # Unencrypted like the immich repo (rumnas -> rumtower): LAN-only data
    # on the raid array. The offsite tier stays encrypted.
    encryption.mode = "none";
    environment = {
      BORG_RSH = "ssh -i /var/lib/borg/.ssh/id_ed25519";
      BORG_UNKNOWN_UNENCRYPTED_REPO_ACCESS_IS_OK = "yes";
    };
    prune.keep = {
      within = "1d";
      daily = 7;
      weekly = 4;
      monthly = 6;
    };
  };

  # Read all files regardless of ownership (house pattern from rumnas).
  systemd.services.borgbackup-job-rumtower-to-rumnas.serviceConfig.AmbientCapabilities = [
    "CAP_DAC_READ_SEARCH"
  ];

  # Stagger against rumnas's midnight jobs. RandomizedDelaySec is a timer
  # option, so it goes on the timer unit the module generates, not the service.
  systemd.timers.borgbackup-job-rumtower-to-rumnas.timerConfig.RandomizedDelaySec = "45min";

  # Alert on failure, mirroring rumnas's ntfy pattern.
  systemd.services.notify-backup-failure = {
    description = "Alert ntfy when a backup job fails";
    serviceConfig.Type = "oneshot";
    path = [ pkgs.curl ];
    script = ''
      exec curl -sS -m 10 -d "rumtower backup to rumnas failed" ntfy.rum.internal/alerts || true
    '';
  };
  systemd.services.borgbackup-job-rumtower-to-rumnas.onFailure = [
    "notify-backup-failure.service"
  ];
}
