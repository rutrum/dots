{ ... }: {
  services.caddyProxy.services.immich.port = 2283;
  services.caddyProxy.services.kiosk.port = 9019;

  services.immich = {
    enable = true;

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

    immichUrl = "http://127.0.0.1:2283";
    port = 3010; # 3000 is Grafana

    # og:image link previews should use the real public URL instead of the
    # proxied request's http://host.
    publicBaseUrl = "https://photos.rutrum.net";

    # openFirewall = false (default): the tailnet reaches 3010 via tailscale0,
    # the LAN does not. The Tailscale ACL is the gate.
  };

  virtualisation.oci-containers.containers = {
    immich-kiosk = {
      # Deliberately left on :latest — the kiosk UI should track Immich
      # styling; no auto-repull happens anyway (oci-containers pulls with
      # policy "missing").
      # ast-grep-ignore: nix-latest-image-tag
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
