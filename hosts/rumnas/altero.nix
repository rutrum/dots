{
  config,
  inputs,
  ...
}:
let
  # /mnt/raid/services has a root-owned parent, so systemd-tmpfiles can safely
  # create dirs owned by the container UID here (under rutrum's home it would
  # refuse with "unsafe path transition" and the bind mount would fail).
  dataDir = "/mnt/raid/services/altero";
in
{
  # port 8000 is taken by paperless
  services.caddyProxy.services.altero.port = 8010;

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
    # host port 8010 -> container port 8000; loopback-only: Caddy proxies to it
    ports = [ "127.0.0.1:8010:8000" ];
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
