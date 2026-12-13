{
  config,
  inputs,
  ...
}:
let
  db-name = "grimmory";
  db-user = "grimmory";
  db-pass = "9k2nq4vbm7xq8wpl4dfr";
  dataDir = "/mnt/raid/homes/rutrum/grimmory";
in
{
  services.caddyProxy.services.grimmory.port = 6060;

  systemd.services = inputs.self.lib.mkPodmanNetwork config "grimmory";

  # pre-create host dirs so podman doesn't create them root-owned
  systemd.tmpfiles.settings."10-grimmory" = {
    "${dataDir}".d = {
      user = "rutrum";
      group = "users";
      mode = "0755";
    };
    "${dataDir}/data".d = {
      user = "rutrum";
      group = "users";
      mode = "0755";
    };
    "${dataDir}/bookdrop".d = {
      user = "rutrum";
      group = "users";
      mode = "0775";
    };
    "${dataDir}/db".d = {
      user = "rutrum";
      group = "users";
      mode = "0755";
    };
  };

  # the containers
  virtualisation.oci-containers.containers = {
    grimmory = {
      image = "ghcr.io/grimmory-tools/grimmory:v3.5.1";
      ports = [ "127.0.0.1:6060:6060" ]; # loopback-only: Caddy proxies to it
      volumes = [
        "${dataDir}/data:/app/data"
        "${dataDir}/bookdrop:/bookdrop"
        "/mnt/raid/homes/rutrum/books:/books"
      ];
      environment = {
        USER_ID = "1000";
        GROUP_ID = "1000";
        TZ = "America/Indiana/Indianapolis";
        DATABASE_URL = "jdbc:mariadb://grimmory-db:3306/${db-name}";
        DATABASE_USERNAME = db-user;
        DATABASE_PASSWORD = db-pass;
        API_DOCS_ENABLED = "true"; # for API-driven imports
        DISK_TYPE = "LOCAL";
      };
      dependsOn = [ "grimmory-db" ];
      autoStart = true;
      networks = [ "grimmory" ];
    };
    grimmory-db = {
      image = "lscr.io/linuxserver/mariadb:11.4.5"; # image pinned by upstream docs
      volumes = [ "${dataDir}/db:/config" ];
      environment = {
        PUID = "1000";
        PGID = "1000";
        TZ = "America/Indiana/Indianapolis";
        MYSQL_ROOT_PASSWORD = "password";
        MYSQL_DATABASE = db-name;
        MYSQL_USER = db-user;
        MYSQL_PASSWORD = db-pass;
      };
      autoStart = true;
      networks = [ "grimmory" ];
    };
  };
}
