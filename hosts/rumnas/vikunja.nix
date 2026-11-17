{
  config,
  lib,
  pkgs,
  ...
}: let
  secrets = config.sops.secrets;
  dumpDir = "/mnt/raid/backups/vikunja";
in {
  # Contains VIKUNJA_SERVICE_SECRET (JWT signing). If unset, Vikunja generates
  # a new secret on every start and logs everyone out. Generate with:
  #   openssl rand -hex 32
  sops.secrets."vikunja/env" = {
    restartUnits = ["vikunja.service"];
  };

  # Unix-socket peer auth, same pattern as firefly.nix / forgejo.nix (no
  # password). The vikunja role matches the service's DynamicUser peer name.
  services.postgresql = {
    ensureDatabases = ["vikunja"];
    ensureUsers = [
      {
        name = "vikunja";
        ensureDBOwnership = true;
      }
    ];
  };

  services.vikunja = {
    enable = true;
    frontendScheme = "http";
    frontendHostname = "vikunja.rum.internal";
    environmentFiles = [secrets."vikunja/env".path];
    # files.basepath (attachments) keeps the module default
    # /var/lib/vikunja/files so the DynamicUser service can write it. The
    # borgbackup job snapshots that directory via vikunja-db-dump below.
  };

  services.caddyProxy.services.vikunja.port = 3456;

  # Backup state: attachments snapshot + logical DB dump, consolidated into
  # dumpDir which borg.nix (cloud-borgbase) picks up. services.postgresqlBackup
  # has a single global location that joplin.nix already owns, so roll our own.
  systemd.services.vikunja-db-dump = {
    description = "Snapshot vikunja attachments and dump its PostgreSQL database";
    after = ["postgresql.service"];
    requires = ["postgresql.service"];
    serviceConfig = {
      Type = "oneshot";
      User = "root";
      ExecStart = pkgs.writeShellScript "vikunja-db-dump" ''
        set -euo pipefail
        umask 077
        mkdir -p ${dumpDir}

        # Refresh the snapshot of attachments (/var/lib/vikunja/files).
        ${pkgs.rsync}/bin/rsync -a --delete /var/lib/vikunja/ ${dumpDir}/files-snapshot/

        # Logical DB dump, as the postgres superuser over the unix socket.
        ${lib.getExe pkgs.util-linux} runuser -u postgres -- \
          ${config.services.postgresql.package}/bin/pg_dump vikunja \
          | ${pkgs.zstd}/bin/zstd -c --rsyncable > ${dumpDir}/vikunja.sql.zst.tmp
        mv ${dumpDir}/vikunja.sql.zst.tmp ${dumpDir}/vikunja.sql.zst
      '';
    };
  };
}
