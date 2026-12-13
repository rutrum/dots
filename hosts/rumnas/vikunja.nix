{
  config,
  lib,
  pkgs,
  ...
}:
let
  dumpDir = "/mnt/raid/backups/vikunja";
in
{
  # VIKUNJA_SERVICE_SECRET is the JWT signing key. If unset, Vikunja generates
  # a new secret on every start and logs everyone out. Generate with:
  #   openssl rand -hex 32
  sops.secrets."vikunja/service-secret" = {
    restartUnits = [ "vikunja.service" ];
  };
  sops.secrets."vikunja/oidc-client-secret" = {
    restartUnits = [ "vikunja.service" ];
  };

  # vikunja uses the module-default SQLite backend
  # (/var/lib/vikunja/vikunja.db). A past config created an empty postgres DB
  # here that pg_dump backed up for years; if it still exists it's unused.

  # OIDC (Pocket ID). The client id is plaintext here (it appears in OIDC
  # redirect URLs); only the client secret comes from sops. The provider key
  # POCKETID fixes the callback path (register in Pocket ID):
  #   https://vikunja.internal.rutrum.net/auth/openid/pocketid
  sops.templates."vikunja/env" = {
    restartUnits = [ "vikunja.service" ];
    content = ''
      VIKUNJA_SERVICE_SECRET=${config.sops.placeholder."vikunja/service-secret"}
      VIKUNJA_AUTH_OPENID_ENABLED=true
      VIKUNJA_AUTH_OPENID_REDIRECT_URL=https://vikunja.internal.rutrum.net/auth/openid/pocketid
      VIKUNJA_AUTH_OPENID_PROVIDERS_POCKETID_NAME=PocketID
      VIKUNJA_AUTH_OPENID_PROVIDERS_POCKETID_AUTHURL=https://pocket-id.internal.rutrum.net
      VIKUNJA_AUTH_OPENID_PROVIDERS_POCKETID_CLIENTID=b62e6f85-7e8a-465f-ab70-3756dddf0e2a
      VIKUNJA_AUTH_OPENID_PROVIDERS_POCKETID_CLIENTSECRET=${
        config.sops.placeholder."vikunja/oidc-client-secret"
      }
      VIKUNJA_AUTH_OPENID_PROVIDERS_POCKETID_SCOPE=openid profile email
      # Vikunja matches OIDC identities to local accounts by issuer+subject
      # first; existing local accounts have no linked subject, so without the
      # fallbacks every OIDC login would mint a brand-new user. These link by
      # matching the Pocket ID email/username instead.
      VIKUNJA_AUTH_OPENID_PROVIDERS_POCKETID_EMAILFALLBACK=true
      VIKUNJA_AUTH_OPENID_PROVIDERS_POCKETID_USERNAMEFALLBACK=true
    '';
  };

  services.vikunja = {
    enable = true;
    frontendScheme = "https";
    frontendHostname = "vikunja.internal.rutrum.net";
    environmentFiles = [
      config.sops.templates."vikunja/env".path
    ];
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
