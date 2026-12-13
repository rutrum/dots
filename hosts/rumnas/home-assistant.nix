{
  pkgs,
  config,
  inputs,
  ...
}:
let
  httpConfig = pkgs.writeText "http.yaml" ''
    http:
      use_x_forwarded_for: true
      trusted_proxies:
        - 127.0.0.1
        - 10.89.0.0/16
  '';
in
{
  services.caddyProxy.services.hass.port = 8082;

  systemd.services = inputs.self.lib.mkPodmanNetwork config "home-assistant";

  virtualisation.oci-containers.containers = {
    home-assistant = {
      image = "ghcr.io/home-assistant/home-assistant:2026.11.3";
      ports = [
        "127.0.0.1:8082:8123"
        "127.0.0.1:1400:1400"
      ]; # loopback-only: Caddy proxies to 8082
      volumes = [
        "/root/volumes/home-assistant/config:/config"
        "/etc/localtime:/etc/localtime:ro"
        "${httpConfig}:/config/packages/http.yaml:ro"
      ];
      # doesn't feel necessary when /localtime is mapped
      #environment = {
      #  TZ = "America/Chicago";
      #};
      autoStart = true;
      extraOptions = [
        # graceful shutdown: HA needs >10s to checkpoint the recorder WAL
        "--stop-timeout=60"
        # Zigbee (EZSP) radio for ZHA
        "--device=/dev/serial/by-id/usb-Silicon_Labs_HubZ_Smart_Home_Controller_6160054B-if01-port0:/dev/ttyUSB1"
      ];
      networks = [ "home-assistant" ];
    };
    zwave-js = {
      image = "docker.io/kpine/zwave-js-server:3.12.0-15.32.4";
      # ports = [ "8083:3000" ]; # shouldn't be necessary, only home-assistant needs this
      environment = {
        S2_ACCESS_CONTROL_KEY = "7764841BC794A54442E324682A550CEF";
        S2_AUTHENTICATED_KEY = "66EA86F088FFD6D7497E0B32BC0C8B99";
        S2_UNAUTHENTICATED_KEY = "2FAB1A27E19AE9C7CC6D18ACEB90C357";
        S0_LEGACY_KEY = "17DFB0C1BED4CABFF54E4B5375E257B3";
      };
      extraOptions = [
        # Find the device for the hub and map it.  Previous config mapped to symlink:
        # HubZ -> /dev/serial/by-path/platform-fd500000.pcie-pci-0000:01:00.0-usb-0:1.2:1.0-port0
        #"--device=/home/rutrum/HubZ:/dev/zwave"
        "--device=/dev/serial/by-id/usb-Silicon_Labs_HubZ_Smart_Home_Controller_6160054B-if00-port0:/dev/zwave"
      ];
      networks = [ "home-assistant" ];
    };
  };
}
