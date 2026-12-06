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

  sops.secrets = {
    "romm/env" = {
      owner = "root";
      restartUnits = [ "podman-romm.service" ];
    };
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
        ENABLE_SCHEDULED_UPDATE_LAUNCHBOX_METADATA = "true";

        # OIDC (Pocket ID). Add these two lines to the "romm/env" sops file
        # (they are secrets, so not set here):
        #   OIDC_CLIENT_ID=<client id from Pocket ID>
        #   OIDC_CLIENT_SECRET=<client secret from Pocket ID>
        # Local logins still work; first OIDC login links by matching email.
        OIDC_ENABLED = "true";
        OIDC_PROVIDER = "pocketid";
        OIDC_PROVIDER_NAME = "Pocket ID";
        OIDC_REDIRECT_URI = "https://romm.internal.rutrum.net/api/oauth/openid";
        OIDC_SERVER_APPLICATION_URL = "https://pocket-id.internal.rutrum.net";
      };
      environmentFiles = [
        "${secrets."romm/env".path}"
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
