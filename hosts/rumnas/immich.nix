{ config, ... }:
{
  services.caddyProxy.services.immich.port = 2283;
  services.caddyProxy.services.kiosk.port = 9019;

  services.immich = {
    enable = true;

    host = "0.0.0.0";
    port = 2283;
    # openFirewall = true; # Caddy-only: reached via immich.internal.rutrum.net
    accelerationDevices = null;

    mediaLocation = "/mnt/raid/immich";

    # onnxruntime prefers the OpenVINO EP, whose OpenCL "GPU" path OOMs on
    # this box (CL_MEM_OBJECT_ALLOCATION_FAILURE) since there is no Intel
    # GPU — only NVIDIA, which this build can't use anyway. Force CPU.
    machine-learning.environment."MACHINE_LEARNING_DEVICE" = "cpu";

    # SSO via Pocket ID. These keys are rendered to /run/immich/config.json,
    # which OVERRIDES what the admin UI stores in the database on every
    # restart — change OAuth settings here, not in the Immich UI.
    settings = {
      server.externalDomain = "https://immich.internal.rutrum.net";
      oauth = {
        enabled = true;
        issuerUrl = "https://pocket-id.internal.rutrum.net";
        # Client IDs are not sensitive (they appear in OIDC redirect URLs),
        # so they live here in plaintext; only the secret comes from sops.
        clientId = "6bbc4cf1-ae97-40c0-9ac2-3cd3eb907e29";
        clientSecret._secret = config.sops.secrets."immich/oidc-client-secret".path;
        scope = "openid email profile";
        autoRegister = true;
        autoLaunch = false; # keep the local-login button visible (break-glass)
        buttonLabel = "Login with Pocket ID";
        mobileEnabled = true; # mobile app callback: app.immich:///oauth-callback
      };
    };
  };

  sops.secrets."immich/oidc-client-secret" = {
    owner = "immich";
    restartUnits = [ "immich-server.service" ];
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
