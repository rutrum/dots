{
  config,
  inputs,
  ...
}:
let
  dataDir = "/mnt/raid/homes/rutrum/altero";
in
{
  services.caddyProxy.services.altero.port = 8000;

  systemd.services = inputs.self.lib.mkPodmanNetwork config "altero";

  # pre-create host dir; altero runs as UID 10001 and keeps its SQLite
  # database and attachment storage together in /data (no separate DB needed
  # for a single-user instance)
  systemd.tmpfiles.settings."10-altero" = {
    "${dataDir}".d = {
      user = "root";
      group = "root";
      mode = "0755";
    };
    "${dataDir}/data".d = {
      user = "10001";
      group = "10001";
      mode = "0755";
    };
  };

  virtualisation.oci-containers.containers.altero = {
    image = "ghcr.io/eseifert/altero:1.0.0-rc.5";
    ports = [ "127.0.0.1:8000:8000" ]; # loopback-only: Caddy proxies to it
    volumes = [ "${dataDir}/data:/data" ];
    environment = {
      ALTERO_PUBLIC_URL = "https://altero.internal.rutrum.net";
      # Caddy connects from the podman network gateway, not 127.0.0.1;
      # trust forwarded headers from private ranges (port is loopback-only).
      ALTERO_FORWARDED_ALLOW_IPS = "10.88.0.0/16,10.89.0.0/16,10.90.0.0/16,10.91.0.0/16,172.16.0.0/12,192.168.0.0/16";
    };
    autoStart = true;
    networks = [ "altero" ];
  };
}
