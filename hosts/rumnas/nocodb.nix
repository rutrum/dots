{
  config,
  pkgs,
  inputs,
  ...
}:
{
  services.caddyProxy.services.nocodb.port = 8081;

  systemd.services = inputs.self.lib.mkPodmanNetwork config "nocodb";

  # the containers
  virtualisation.oci-containers.containers = {
    nocodb = {
      image = "docker.io/nocodb/nocodb:0.264.2";
      ports = [ "127.0.0.1:8081:8080" ]; # loopback-only: Caddy proxies to it
      volumes = [
        "/mnt/barracuda/nocodb/data:/usr/app/data"
      ];
      environment = {
        NC_DB = "pg://nocodb-db:5432?u=postgres&p=password&d=root_db";
      };
      dependsOn = [ "nocodb-db" ];
      autoStart = true;
      networks = [ "nocodb" ];
    };
    nocodb-db = {
      image = "docker.io/library/postgres:16"; # official docker images use "library/"
      volumes = [ "/mnt/barracuda/nocodb/db:/var/lib/postgresql/data" ];
      # ports = ["5432:5432"];
      autoStart = true;
      environment = {
        POSTGRES_DB = "root_db";
        POSTGRES_USER = "postgres";
        POSTGRES_PASSWORD = "password";
      };
      networks = [ "nocodb" ];
    };
  };
}
