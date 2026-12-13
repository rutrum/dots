{
  config,
  pkgs,
  inputs,
  ...
}:
let
  db-name = "romm";
  db-user = "romm-user";
  db-pass = "12hbefjk3df2jkl3kdf";
  secrets = config.sops.secrets;
in
{
  services.caddyProxy.services.romm.port = 8087;

  sops.secrets."romm/auth-secret-key".restartUnits = [ "podman-romm.service" ];
  sops.secrets."romm/screenscraper-user".restartUnits = [ "podman-romm.service" ];
  sops.secrets."romm/screenscraper-password".restartUnits = [ "podman-romm.service" ];
  sops.secrets."romm/oidc-client-secret".restartUnits = [ "podman-romm.service" ];

  # Only secret values live here; the non-sensitive env vars are plain
  # `environment` entries on the container above.
  sops.templates."romm/env" = {
    restartUnits = [ "podman-romm.service" ];
    content = ''
      ROMM_AUTH_SECRET_KEY=${config.sops.placeholder."romm/auth-secret-key"}
      SCREENSCRAPER_USER=${config.sops.placeholder."romm/screenscraper-user"}
      SCREENSCRAPER_PASSWORD=${config.sops.placeholder."romm/screenscraper-password"}
      OIDC_CLIENT_SECRET=${config.sops.placeholder."romm/oidc-client-secret"}
    '';
  };

  systemd.services = inputs.self.lib.mkPodmanNetwork config "romm";

  # the containers
  virtualisation.oci-containers.containers = {
    romm = {
      image = "docker.io/rommapp/romm:5.4.1";
      ports = [ "127.0.0.1:8087:8080" ]; # loopback-only: Caddy proxies to it
      volumes = [
        "/mnt/raid/homes/rutrum/romm/library:/romm/library"
        "/mnt/raid/homes/rutrum/romm/assets:/romm/assets"
        "/mnt/raid/homes/rutrum/romm/config:/romm/config"
        "romm-resources:/romm/resources"
        "romm-redis:/redis-data"
      ];
      environment = {
        DB_HOST = "romm-db";
        DB_NAME = db-name;
        DB_USER = db-user;
        DB_PASSWD = db-pass;
        HASHEOUS_API_ENABLED = "true";
        LAUNCHBOX_API_ENABLED = "true";
        FLASHPOINT_API_ENABLED = "true";
        ENABLE_SCHEDULED_UPDATE_LAUNCHBOX_METADATA = "true";

        # OIDC (Pocket ID). The client id is not sensitive (it appears in OIDC
        # redirect URLs), so it lives here in plaintext. The client secret,
        # auth secret key and ScreenScraper credentials come from the rendered
        # "romm/env" sops template below. Local logins still work; first OIDC
        # login links by matching email.
        OIDC_ENABLED = "true";
        OIDC_PROVIDER = "pocketid";
        OIDC_PROVIDER_NAME = "Pocket ID";
        OIDC_CLIENT_ID = "e7cb6721-a1ac-4255-b5f3-ff35770f3ed3";
        OIDC_REDIRECT_URI = "https://romm.internal.rutrum.net/api/oauth/openid";
        OIDC_SERVER_APPLICATION_URL = "https://pocket-id.internal.rutrum.net";
      };
      environmentFiles = [
        config.sops.templates."romm/env".path
      ];
      dependsOn = [ "romm-db" ];
      autoStart = true;
      networks = [ "romm" ];
    };
    romm-db = {
      image = "docker.io/library/mariadb:12.1.2-ubi"; # official docker images use "library/"
      volumes = [ "romm-db:/var/lib/mysql" ];
      autoStart = true;
      environment = {
        MARIADB_ROOT_PASSWORD = "password";
        MARIADB_DATABASE = "romm";
        MARIADB_USER = db-user;
        MARIADB_PASSWORD = db-pass;
      };
      networks = [ "romm" ];
    };
  };
}
