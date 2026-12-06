{ config, pkgs, ... }:
let
  secrets = config.sops.secrets;
in
{
  services.caddyProxy.services.forgejo.port = 3333;

  services.postgresql = {
    ensureDatabases = [ "forgejo" ];
    ensureUsers = [
      {
        name = "forgejo";
        ensureDBOwnership = true;
      }
    ];
  };

  services.forgejo = {
    enable = true;
    # 17.x stable line (module default is the 15.x LTS)
    package = pkgs.forgejo;
    stateDir = "/mnt/raid/services/forgejo";
    database = {
      type = "postgres";
      host = "/run/postgresql";
      name = "forgejo";
      user = "forgejo";
    };
    lfs.enable = true;
    settings = {
      server = {
        DOMAIN = "forgejo.internal.rutrum.net";
        ROOT_URL = "https://forgejo.internal.rutrum.net/";
        HTTP_PORT = 3333;
        SSH_DOMAIN = "forgejo.internal.rutrum.net";
        SSH_PORT = 2222;
        SSH_LISTEN_PORT = 2222;
        START_SSH_SERVER = true;
      };
      service = {
        DISABLE_REGISTRATION = true;
      };
      actions = {
        ENABLED = false;
      };
      repository = {
        DEFAULT_BRANCH = "main";
      };
    };
    dump = {
      enable = true;
      interval = "04:31";
      backupDir = "/mnt/raid/backups/forgejo";
    };
  };

  networking.firewall.allowedTCPPorts = [ 2222 ];

  # OIDC (Pocket ID) is configured in the admin UI (it lives in the DB, not
  # app.ini): Site Administration -> Authentication Sources -> Add
  # Authentication Source. Type OAuth2, name PocketID, provider OpenID
  # Connect, scopes "openid email profile", discovery URL
  # https://pocket-id.internal.rutrum.net/.well-known/openid-configuration.
  # Callback URL to register in Pocket ID:
  #   https://forgejo.internal.rutrum.net/user/oauth2/PocketID/callback
  # First OIDC login with a matching email links the existing account.
  # NOTE: ROOT_URL changed from http://forgejo.rum.internal — http git
  # remotes need `git remote set-url origin https://forgejo.internal.rutrum.net/<owner>/<repo>.git`
  # (SSH remotes are unaffected).
}
