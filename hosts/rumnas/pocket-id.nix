{
  config,
  ...
}:
{
  # Pocket ID: passkey-based OIDC provider, the single sign-on for the stack.
  # https://pocket-id.org
  services.pocket-id = {
    enable = true;
    # ENCRYPTION_KEY is loaded from a sops secret via systemd credentials,
    # so it never lands in the world-readable Nix store.
    credentials.ENCRYPTION_KEY = config.sops.secrets."pocket_id".path;
    settings = {
      # The issuer URL baked into every OIDC redirect URI. Use the TLS vhost
      # (not the plain-HTTP rum.internal one) so it stays consistent.
      APP_URL = "https://pocket-id.internal.rutrum.net";
      TRUST_PROXY = true;
    };
  };

  # Serves http://pocket-id.rum.internal and
  # https://pocket-id.internal.rutrum.net (wildcard cert).
  services.caddyProxy.services.pocket-id.port = 1411;

  sops.secrets."pocket_id" = {
    owner = config.services.pocket-id.user;
    restartUnits = [ "pocket-id.service" ];
  };
}
