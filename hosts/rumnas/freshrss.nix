{
  config,
  pkgs,
  ...
}:
let
  mount_dir = "/mnt/raid/services/freshrss";
in
{
  services.caddyProxy.services.freshrss.port = 8085;

  virtualisation.oci-containers.containers = {
    freshrss = {
      image = "docker.io/freshrss/freshrss:1.26.2";
      ports = [ "127.0.0.1:8085:80" ]; # loopback-only: Caddy proxies to it
      volumes = [
        "${mount_dir}/data:/var/www/FreshRSS/data"
        "${mount_dir}/extensions:/var/www/FreshRSS/extensions"
      ];
      autoStart = true;
      environment = {
        TZ = "US/Indiana/Indianapolis";
        CRON_MIN = "13,43";

        ADMIN_EMAIL = "dave@rutrum.net";
        ADMIN_PASSWORD = "freshrss";
        ADMIN_API_PASSWORD = "freshrss";
      };
    };
  };
}
