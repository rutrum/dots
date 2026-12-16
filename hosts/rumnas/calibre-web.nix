# Calibre-Web-NextGen (CWNG) serving the calibre library at
# /mnt/raid/homes/rutrum/books. Replaces stock services.calibre-web.
#
# configDir points at the stock calibre-web state dir so users, settings
# and shelves carry over: CWNG migrates app.db in place on first start.
# Before the first switch, back up /var/lib/calibre-web/app.db.
{
  inputs,
  ...
}:
let
  calibreLibrary = "/mnt/raid/homes/rutrum/books";
  # New books dropped here are auto-imported. WARNING: files in this
  # folder are deleted after processing; never store books here.
  ingestDir = "/mnt/raid/homes/rutrum/books-ingest";
in
{
  imports = [ inputs.calibre-web-nextgen.nixosModules.default ];

  services.calibre-web-nextgen = {
    enable = true;
    # Stock calibre-web state, reused for migration.
    configDir = "/var/lib/calibre-web";
    # The account from the stock service; the media group grants write
    # access to the library (rutrum:media, 0775).
    user = "calibre-web";
    group = "media";
    # Caddy-only: reached via calibre-web.internal.rutrum.net
    # (listenAddress defaults to 127.0.0.1).
    libraryDir = calibreLibrary;
    ingestDir = ingestDir;
  };

  # The module only creates configDir; the shared library and ingest
  # folders must exist with the right ownership.
  systemd.tmpfiles.settings."10-calibre-library" = {
    "${calibreLibrary}".d = {
      user = "rutrum";
      group = "media";
      mode = "0775";
    };
    "${calibreLibrary}/metadata.db".f = {
      user = "rutrum";
      group = "media";
      mode = "0664";
    };
    "${ingestDir}".d = {
      user = "calibre-web";
      group = "media";
      mode = "0775";
    };
  };
}
