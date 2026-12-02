{
  config,
  lib,
  pkgs,
  ...
}:
let
  secrets = config.sops.secrets;
  dumpDir = "/mnt/raid/backups/vikunja";
in
{
  # Contains VIKUNJA_SERVICE_SECRET (JWT signing). If unset, Vikunja generates
  # a new secret on every start and logs everyone out. Generate with:
  #   openssl rand -hex 32
  sops.secrets."vikunja/env" = {
    restartUnits = [ "vikunja.service" ];
  };

  # vikunja uses the module-default SQLite backend
  # (/var/lib/vikunja/vikunja.db). A past config created an empty postgres DB
  # here that pg_dump backed up for years; if it still exists it's unused.

  services.vikunja = {
    enable = true;
    frontendScheme = "http";
    frontendHostname = "vikunja.rum.internal";
    environmentFiles = [ secrets."vikunja/env".path ];
    # files.basepath (attachments) keeps the module default
    # /var/lib/vikunja/files so the DynamicUser service can write it. The
    # borgbackup job snapshots that directory via vikunja-db-dump below.
  };

  services.caddyProxy.services.vikunja.port = 3456;

  # Backup state: attachments snapshot + consistent SQLite DB copy, both in
  # dumpDir which borg.nix (cloud-borgbase) picks up.
  systemd.services.vikunja-db-dump = {
    description = "Snapshot vikunja attachments and copy its SQLite database";
    # SQLite backend: no postgres dep, only vikunja.service must be up.
    after = [ "vikunja.service" ];
    serviceConfig = {
      Type = "oneshot";
      User = "root";
      ExecStart = pkgs.writeShellScript "vikunja-db-dump" ''
        set -euo pipefail
        umask 077
        mkdir -p ${dumpDir}

        # Attachments subtree only; the SQLite DB gets a consistent copy below.
        ${pkgs.rsync}/bin/rsync -a --delete /var/lib/vikunja/files/ ${dumpDir}/files-snapshot/

        # Online backup API -> consistent copy under WAL writes; `.timeout`
        # avoids the same 0ms-lock footgun as borg.nix; tmp+mv avoids partials.
        ${pkgs.sqlite}/bin/sqlite3 \
          -cmd ".timeout 300000" \
          /var/lib/vikunja/vikunja.db \
          ".backup '${dumpDir}/vikunja.db.snapshot.tmp'"
        mv ${dumpDir}/vikunja.db.snapshot.tmp ${dumpDir}/vikunja.db.snapshot
        test -s ${dumpDir}/vikunja.db.snapshot
      '';
    };
  };
}
