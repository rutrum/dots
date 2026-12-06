{
  config,
  ...
}:
{
  # Grafana dashboards, fed by prometheus.nix. Reached via
  # grafana.rum.internal / grafana.internal.rutrum.net (caddyProxy entry in
  # configuration.nix).
  services.grafana = {
    enable = true;
    settings = {
      server = {
        http_addr = "0.0.0.0";
        http_port = 3000;
        domain = "grafana.rum.internal";
        # OAuth redirect_uri is derived from root_url; pin it to the TLS
        # vhost so the callback registered in Pocket ID always matches.
        root_url = "https://grafana.internal.rutrum.net";
      };

      security = {
        allow_embedding = true;
        cookie_samesite = "disabled";
        secret_key = "$__file{${config.sops.secrets."grafana/secret_key".path}}";
      };

      # Keep the local admin login working as break-glass access if
      # Pocket ID is unreachable.
      auth = {
        oauth_allow_insecure_email_lookup = true;
      };

      # Pocket ID (passkey SSO) via generic OAuth. Callback URL to register
      # in Pocket ID: https://grafana.internal.rutrum.net/login/generic_oauth
      "auth.generic_oauth" = {
        enabled = true;
        name = "Pocket ID";
        auth_url = "https://pocket-id.internal.rutrum.net/authorize";
        token_url = "https://pocket-id.internal.rutrum.net/api/oidc/token";
        client_id = "$__file{${config.sops.secrets."grafana/oidc_client_id".path}}";
        client_secret = "$__file{${config.sops.secrets."grafana/oidc_client_secret".path}}";
        scopes = "openid email profile";
        use_pkce = true;
        use_refresh_token = true;
        email_attribute_name = "email:primary";
        skip_org_role_sync = true;
        allow_sign_up = true;
      };
    };
  };

  sops.secrets."grafana/secret_key" = {
    owner = "grafana";
    restartUnits = [ "grafana.service" ];
  };

  # Pocket ID OIDC client credentials (filled in after the client is created
  # in the Pocket ID admin UI).
  sops.secrets."grafana/oidc_client_id" = {
    owner = "grafana";
    restartUnits = [ "grafana.service" ];
  };
  sops.secrets."grafana/oidc_client_secret" = {
    owner = "grafana";
    restartUnits = [ "grafana.service" ];
  };
}
