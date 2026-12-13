{
  config,
  ...
}:
{
  services.caddyProxy.services.mealie.port = 9000;

  # OIDC (Pocket ID). The client id is plaintext here (it appears in OIDC
  # redirect URLs); only the client secret comes from sops, rendered into the
  # env file (credentialsFile) rather than `settings`, which would embed the
  # secret in the world-readable systemd unit. Register in Pocket ID with
  # callback URL:
  #   https://mealie.internal.rutrum.net/login
  sops.templates."mealie/oidc.env" = {
    restartUnits = [ "mealie.service" ];
    content = ''
      OIDC_CLIENT_ID=a1c3cf00-93cb-48bd-812d-d6ba2b3896e7
      OIDC_CLIENT_SECRET=${config.sops.placeholder."mealie/oidc-client-secret"}
    '';
  };
  sops.secrets."mealie/oidc-client-secret" = {
    restartUnits = [ "mealie.service" ];
  };

  services.mealie = {
    enable = true;
    port = 9000;
    credentialsFile = config.sops.templates."mealie/oidc.env".path;
    settings = {
      BASE_URL = "https://mealie.internal.rutrum.net";
      OIDC_AUTH_ENABLED = "true";
      OIDC_PROVIDER_NAME = "Pocket ID";
      # Mealie refuses OIDC logins unless the ID token carries
      # email_verified=true (log: "email_verified claim is missing or false").
      # Pocket ID emits it straight from the user's verified flag, which is
      # false for admin-created users, so trust Pocket ID's email instead.
      OIDC_REQUIRES_EMAIL_VERIFICATION = "false";
      OIDC_CONFIGURATION_URL = "https://pocket-id.internal.rutrum.net/.well-known/openid-configuration";
      # Local login stays available as break-glass (ALLOW_PASSWORD_LOGIN
      # defaults to true); no auto-redirect either.
      OPENAI_BASE_URL = "http://local-ai.rum.internal/v1";
      OPENAI_API_KEY = "local-ai-dummy-key";
      OPENAI_MODEL = "gemma-4-12b-it-qat-q4_0";
      OPENAI_WORKERS = "2";
      OPENAI_ENABLE_IMAGE_SERVICES = "true";
    };
  };
}
