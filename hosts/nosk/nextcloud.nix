{
  config,
  lib,
  pkgs,
  ...
}:
{
  services.nextcloud = {
    enable = true;
    package = pkgs.nextcloud35;
    hostName = "cloud.rutrum.net";

    # Use HTTPS
    https = true;

    # Database configuration - PostgreSQL
    database.createLocally = true;
    config = {
      dbtype = "pgsql";
      adminuser = "admin";
      # adminpassFile is required - create a simple password file
      # You can change the password later via web UI or occ command
      adminpassFile = toString (pkgs.writeText "nextcloud-admin-pass" "CHANGE_ME_ON_FIRST_LOGIN");
    };

    # PHP settings
    phpOptions = {
      "opcache.interned_strings_buffer" = "16";
      "opcache.memory_consumption" = "128";
      # Nextcloud ships well over 10k PHP files; keep them all cached so a
      # request never has to re-compile app code (saves CPU on every page).
      "opcache.max_accelerated_files" = "20000";
      # The module ties memory_limit to maxUploadSize (16G). Uploads stream to
      # disk, so 16G is only a runaway cap; 512M is plenty and lets PHP abort a
      # bad request instead of risking the OOM killer on this 1 GiB VPS.
      memory_limit = lib.mkForce "512M";
    };

    # Maximum upload size
    maxUploadSize = "16G";

    # PHP-FPM pool. The module default targets a 4 GiB box and keeps 6-18
    # workers warm, which alone can idle 0.5-1.5 GiB. This box has ~1 GiB, so
    # keep only a couple of workers warm and cap concurrency at 8, well below the
    # default 120; a personal files/sync workload rarely needs more than a
    # handful of simultaneous PHP requests.
    poolSettings = {
      pm = "dynamic";
      "pm.max_children" = "8";
      "pm.start_servers" = "2";
      "pm.min_spare_servers" = "1";
      "pm.max_spare_servers" = "4";
      "pm.max_requests" = "500";
      "pm.status_path" = "/status";
    };

    # Apps come from the nix store and are upgraded with nixpkgs, so the daily
    # `occ app:update --all` is pure churn (the app store is already disabled
    # whenever extraApps is non-empty).
    autoUpdateApps.enable = false;
    appstoreEnable = false;

    # Enable some useful apps
    extraAppsEnable = true;
    extraApps = with config.services.nextcloud.package.packages.apps; {
      inherit
        calendar
        contacts
        tasks
        bookmarks
        notes
        ;
    };

    settings = {
      # Trust the Caddy reverse proxy
      trusted_proxies = [ "127.0.0.1" ];
      overwriteprotocol = "https";

      # Performance settings
      "memcache.local" = "\\OC\\Memcache\\APCu";
      "memcache.distributed" = "\\OC\\Memcache\\Redis";
      "memcache.locking" = "\\OC\\Memcache\\Redis";
      redis = {
        host = "/run/redis-nextcloud/redis.sock";
        port = 0;
      };

      # Default phone region
      default_phone_region = "US";

      # --- Preview (thumbnail) tuning -------------------------------------
      # Previews are the main CPU + disk cost for a files-first instance. These
      # keep normal image thumbnails in the file list but stop large images
      # from being decoded at full resolution and cap concurrent generation.
      preview_max_x = 2048;
      preview_max_y = 2048;
      preview_max_memory = 128;
      preview_max_filesize_image = 25;
      preview_concurrency_new = 2;
      preview_concurrency_all = 4;

      # --- Retention ------------------------------------------------------
      # The default ("auto") keeps trash/versions forever unless space is
      # needed. Bound them so deleted/changed data is really reclaimed.
      trashbin_retention_obligation = "auto, 30";
      versions_retention_obligation = "auto, 30";
    };
  };

  # Redis for Nextcloud caching / transactional file locking
  services.redis.servers.nextcloud = {
    enable = true;
    user = "nextcloud";
    # Cache + locks are reconstructible; skip RDB snapshots to avoid periodic
    # forks and disk writes.
    save = [ ];
    settings = {
      maxmemory = "128mb";
      "maxmemory-policy" = "volatile-lru";
    };
  };

  # Nextcloud uses nginx internally, listening on a unix socket by default
  # We need to make nginx listen on a TCP port so Caddy can proxy to it
  services.nginx.virtualHosts.${config.services.nextcloud.hostName} = {
    listen = [
      {
        addr = "127.0.0.1";
        port = 8080;
      }
    ];
  };

  # Configure Caddy to proxy to nginx
  services.caddy.virtualHosts."cloud.rutrum.net".extraConfig = ''
    reverse_proxy http://127.0.0.1:8080
  '';
}
