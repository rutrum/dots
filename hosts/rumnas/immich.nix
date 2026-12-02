{ perSystem, ... }: {
  services.caddyProxy.services.immich.port = 2283;
  services.caddyProxy.services.kiosk.port = 9019;

  services.immich = {
    enable = true;

    # Immich 2.7.5 is EOL/insecure in release-26.05 (CVE-2026-59258,
    # CVE-2026-82272). Pull 3.x from nixpkgs-unstable until 26.11 ships it.
    # TODO: move to stable on 26.11 release
    package = perSystem.nixpkgs-unstable.immich;

    host = "0.0.0.0";
    port = 2283;
    # openFirewall = true; # Caddy-only: reached via immich.rum.internal
    accelerationDevices = null;

    mediaLocation = "/mnt/raid/immich";
  };

  users.users.immich.extraGroups = [
    "video"
    "render"
  ];

  # Public read-only access to shared albums without exposing Immich itself.
  # Deny-by-default proxy: only requests matching an existing Immich shared
  # link pass; everything else 404s. No API key, stateless. Reached only from
  # nosk over the tailnet (tailscale0 is a trustedInterfaces), which Caddy then
  # publishes as photos.rutrum.net.
  services.immich-public-proxy = {
    enable = true;

    # release-26.05 ships IPP 1.15.6 (pre-3.0); track unstable for 3.4.0, same
    # pattern as services.immich above.
    package = perSystem.nixpkgs-unstable.immich-public-proxy;

    immichUrl = "http://127.0.0.1:2283";
    port = 3010; # 3000 is Grafana

    # openFirewall = false (default): the tailnet reaches 3010 via tailscale0,
    # the LAN does not. The Tailscale ACL is the gate.
  };

  # The module doesn't expose PUBLIC_BASE_URL; set it so og:image link previews
  # use the real public URL instead of the proxied request's http://host.
  systemd.services.immich-public-proxy.environment.PUBLIC_BASE_URL = "https://photos.rutrum.net";

  virtualisation.oci-containers.containers = {
    immich-kiosk = {
      image = "ghcr.io/damongolding/immich-kiosk:latest";
      ports = [ "127.0.0.1:9019:3000" ]; # loopback-only: Caddy proxies to it
      environment = {
        KIOSK_IMMICH_URL = "http://host.containers.internal:2283";
        KIOSK_IMMICH_API_KEY = "F1rt9bxYZu3WIcIHMatbpkNWU9fsmPHwUhDfEY4HRNQ";
      };
      autoStart = true;
    };
  };
}
