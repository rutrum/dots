{
  config,
  pkgs,
  ...
}:
let
  secrets = config.sops.secrets;
  # Where backup repos and snapshot dirs live on this host. rumtower's
  # outgoing job pushes into backupDir/rumtower here (see
  # hosts/rumtower/borg.nix).
  backupDir = "/mnt/raid/backups";
  # Repo root on rumtower (matches backupDir in hosts/rumtower/borg.nix).
  # The local-rumtower job writes its immich repo there.
  rumtowerBackupDir = "/mnt/barracuda/backup";
in
{
  imports = [ ../../modules/nixos/borg.nix ];

  # Secrets owned by borg
  sops.secrets."borg/rumnas-borgbase-passphrase".owner = "borg";

  # Backup jobs
  services.borgbackup.jobs = {
    # Local backup: rumnas -> rumtower
    local-rumtower = {
      paths = [
        "/mnt/raid/immich/library"
        "/mnt/raid/immich/upload"
        "/mnt/raid/immich/profile"
        "/mnt/raid/immich/backups"
        "/mnt/raid/homes/rutrum/media/home_video"
        # Storage tiers (modules/nixos/storage.nix): the vault copies of
        # guard and keep, backed up to rumtower's disk. guard is also
        # swept offsite by cloud-borgbase.
        config.storage.paths.guard.root
        config.storage.paths.keep.root
      ];
      patterns = [ "- **/.direnv" ];
      compression = "auto,lzma";
      startAt = [ ]; # Triggered by backup-immich-cooldown
      user = "borg";
      doInit = false;
      repo = "ssh://borg@rumtower${rumtowerBackupDir}/immich";
      environment = {
        BORG_RSH = "ssh -i /var/lib/borg/.ssh/id_ed25519";
        BORG_UNKNOWN_UNENCRYPTED_REPO_ACCESS_IS_OK = "yes";
      };
      encryption.mode = "none";
    };

    # Cloud backup: rumnas -> BorgBase
    cloud-borgbase = {
      paths = [
        "/mnt/raid/services/paperless"
        "/mnt/raid/services/freshrss"
        # Consistent SQLite snapshot written by the preHook below; the live
        # db.sqlite3 is excluded (see patterns).
        "/mnt/raid/backups/paperless-db"
        # Pocket ID: SQLite snapshot (see preHook below). Its signing keys and
        # passkey DB are unrecoverable elsewhere; losing them breaks every
        # app's OIDC client registration.
        "/mnt/raid/backups/pocket-id-db"
        # Joplin's item storage is a podman volume (see hosts/rumnas/joplin.nix).
        "/var/lib/containers/storage/volumes/joplin-data/_data"
        "/mnt/raid/backups/forgejo"
        "/mnt/raid/backups/joplin"
        # Vikunja: DB dump + attachment snapshot, produced by
        # vikunja-db-dump.service (see hosts/rumnas/vikunja.nix), which is
        # pulled into this job's transaction via the requires/after below.
        "/mnt/raid/backups/vikunja"
        "/mnt/raid/immich/library"
        "/mnt/raid/immich/upload"
        "/mnt/raid/immich/profile"
        "/mnt/raid/immich/backups"
        # Storage tiers (modules/nixos/storage.nix): the guard tier
        # root, including rumtower's syncthing landing zone guard/rumtower.
        config.storage.paths.guard.root
      ];
      patterns = [
        "- **/.direnv"
        # Paperless: live SQLite DB (snapshot is in /mnt/raid/backups/
        # paperless-db), rebuildable Whoosh index, logs, and the celery beat
        # schedule -- all churn mid-backup and made borg exit 1.
        "- /mnt/raid/services/paperless/db.sqlite3*"
        "- /mnt/raid/services/paperless/index"
        "- /mnt/raid/services/paperless/log"
        "- /mnt/raid/services/paperless/celerybeat-schedule.db"
      ];
      compression = "auto,lzma";
      startAt = "daily";
      user = "borg";
      doInit = false;
      repo = "ssh://jju2y3ar@jju2y3ar.repo.borgbase.com/./repo";
      # preHook writes the DB snapshot here; ProtectSystem=strict needs this.
      readWritePaths = [
        "${backupDir}/paperless-db"
        "${backupDir}/pocket-id-db"
      ];
      # Online backup API -> consistent snapshot under concurrent writes.
      # `.timeout` matters: celery beat can hold a write lock at 00:00 and
      # sqlite3's default busy timeout is 0, which aborts the whole borg run.
      # tmp+mv so a failed dump never leaves a partial file at the snapshot.
      preHook = ''
        ${pkgs.sqlite}/bin/sqlite3 \
          -cmd ".timeout 300000" \
          /mnt/raid/services/paperless/db.sqlite3 \
          ".backup '${backupDir}/paperless-db/db.sqlite3.snapshot.tmp'"
        mv ${backupDir}/paperless-db/db.sqlite3.snapshot.tmp \
          ${backupDir}/paperless-db/db.sqlite3.snapshot
        # Pocket ID: same snapshot pattern, all DBs in its data dir.
        for db in /var/lib/pocket-id/*.db; do
          [ -e "$db" ] || continue
          name=$(basename "$db" .db)
          ${pkgs.sqlite}/bin/sqlite3 \
            -cmd ".timeout 300000" \
            "$db" \
            ".backup '${backupDir}/pocket-id-db/$name.snapshot.tmp'"
          mv "${backupDir}/pocket-id-db/$name.snapshot.tmp" \
            "${backupDir}/pocket-id-db/$name.snapshot"
        done
      '';
      environment = {
        BORG_RSH = "ssh -i /var/lib/borg/.ssh/id_ed25519";
      };
      encryption = {
        mode = "repokey-blake2";
        passCommand = "cat ${secrets."borg/rumnas-borgbase-passphrase".path}";
      };
    };
  };

  # Run the vikunja dump inside the borg transaction so a fresh backup state
  # always exists before the archive is written.
  systemd.services.borgbackup-job-cloud-borgbase = {
    after = [ "vikunja-db-dump.service" ];
    requires = [ "vikunja-db-dump.service" ];
  };

  # Snapshot dirs for the borg preHook dumps (run as the borg user).
  systemd.tmpfiles.rules = [
    "d ${backupDir}/paperless-db 0700 borg borg - -"
    "d ${backupDir}/pocket-id-db 0700 borg borg - -"
  ];

  # Grant CAP_DAC_READ_SEARCH to borg backup services
  # This allows the borg user to read all files without needing ACLs
  systemd.services.borgbackup-job-local-rumtower.serviceConfig.AmbientCapabilities = [
    "CAP_DAC_READ_SEARCH"
  ];
  systemd.services.borgbackup-job-cloud-borgbase.serviceConfig.AmbientCapabilities = [
    "CAP_DAC_READ_SEARCH"
  ];

  # Wrapper service with 24h cooldown (triggered by rumtower on boot)
  systemd.services.backup-immich-cooldown = {
    description = "Backup Immich to rumtower (with 24h cooldown)";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];

    serviceConfig = {
      Type = "oneshot";
      User = "root";
    };

    path = with pkgs; [
      coreutils
      systemd
      curl
    ];

    script = ''
      STAMP_FILE="/var/lib/backup-stamps/immich-rumtower"
      MIN_INTERVAL=$((24 * 60 * 60))

      mkdir -p "$(dirname "$STAMP_FILE")"

      if [ -f "$STAMP_FILE" ]; then
        LAST=$(cat "$STAMP_FILE")
        NOW=$(date +%s)
        DIFF=$((NOW - LAST))
        if [ $DIFF -lt $MIN_INTERVAL ]; then
          echo "Last backup was $((DIFF / 3600)) hours ago (min: 24h), skipping"
          exit 0
        fi
      fi

      # --wait: borgbackup units are Type=simple, so a plain `systemctl
      # start` returns success the moment the process spawns -- a fast
      # failure would be recorded as a success stamp (and skip the alert).
      # --wait blocks until the job terminates and propagates its result.
      if systemctl start --wait borgbackup-job-local-rumtower.service; then
        date +%s > "$STAMP_FILE"
        echo "Backup completed"
      else
        curl -d "Immich backup to rumtower failed" ntfy.rum.internal/alerts || true
        exit 1
      fi
    '';
  };
}
