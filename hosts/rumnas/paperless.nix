{ config, ... }:
{
  # openFirewall removed: Caddy-only, reached via paperless.rum.internal

  services.paperless = {
    enable = true;
    address = "0.0.0.0";
    port = 8000;
    dataDir = "/mnt/raid/services/paperless";
    settings = {
      # Canonical URL. Tells Django its real (https) origin so CSRF and the
      # OIDC callback URLs work behind Caddy; without it Django sees plain
      # HTTP on the loopback leg and rejects logins with CSRF 403.
      PAPERLESS_URL = "https://paperless.internal.rutrum.net";
      # Trust Caddy's X-Forwarded-Proto so Django knows the client used TLS.
      PAPERLESS_PROXY_SSL_HEADER = ''["HTTP_X_FORWARDED_PROTO","https"]'';

      PAPERLESS_OCR_USER_ARGS = ''{"invalidate_digital_signatures": true}'';

      # --- AI / RAG semantic search via LocalAI ---
      # LocalAI (localai.rum.internal:8089) serves both an OpenAI-compatible
      # chat/LLM channel and embeddings channel from the same /v1 base URL.
      PAPERLESS_AI_ENABLED = true;
      PAPERLESS_AI_LLM_BACKEND = "openai-like";
      PAPERLESS_AI_LLM_ENDPOINT = "http://local-ai.rum.internal/v1";
      PAPERLESS_AI_LLM_API_KEY = "local-ai-dummy-key"; # LocalAI ignores this
      PAPERLESS_AI_LLM_MODEL = "gemma-4-12b-it-qat-q4_0"; # existing LLM for RAG answers
      # Embeddings for semantic search
      PAPERLESS_AI_LLM_EMBEDDING_BACKEND = "openai-like";
      PAPERLESS_AI_LLM_EMBEDDING_MODEL = "nemotron-3-embed-1b-q4";
      PAPERLESS_AI_LLM_EMBEDDING_ENDPOINT = "http://local-ai.rum.internal/v1";
    };

    # Pocket ID (passkey SSO). The OIDC env vars come from a sops-rendered
    # template (see below) since settings land in a world-readable store file.
    environmentFile = config.sops.templates."paperless/oidc.env".path;
  };

  # Callback URL to register in Pocket ID (provider_id must stay "pocket-id"):
  #   https://paperless.internal.rutrum.net/accounts/oidc/pocket-id/login/callback/
  sops.templates."paperless/oidc.env" = {
    owner = "paperless";
    # Pick up new client credentials without a manual restart.
    restartUnits = [ "paperless-web.service" ];
    content = ''
      PAPERLESS_APPS=allauth.socialaccount.providers.openid_connect
      PAPERLESS_SOCIALACCOUNT_PROVIDERS={"openid_connect":{"SCOPE":["openid","profile","email"],"OAUTH_PKCE_ENABLED":true,"APPS":[{"provider_id":"pocket-id","name":"Pocket ID","client_id":"${
        config.sops.placeholder."paperless/oidc_client_id"
      }","secret":"${
        config.sops.placeholder."paperless/oidc_client_secret"
      }","settings":{"server_url":"https://pocket-id.internal.rutrum.net"}}]}}
    '';
  };

  sops.secrets."paperless/oidc_client_id" = {
    restartUnits = [ "paperless-web.service" ];
  };
  sops.secrets."paperless/oidc_client_secret" = {
    restartUnits = [ "paperless-web.service" ];
  };
}
