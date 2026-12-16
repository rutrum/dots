{ config, pkgs, ... }:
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
        ENABLED = true;
        DEFAULT_ACTIONS_URL = "github"; # for actions/checkout etc.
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

  # Native runner: jobs execute on rumnas as a dynamic system user (trust boundary = Forgejo access)
  sops.secrets."forgejo/runner-token" = { };

  services.forgejo-runner = {
    package = pkgs.forgejo-runner;
    instances.default = {
      enable = true;
      settings = {
        runner.labels = [ "native:host" ];
        server.connections.default = {
          url = "https://forgejo.internal.rutrum.net/";
          # not secret; from Create-new-runner in the admin UI
          uuid = "d7a40ecc-940f-464d-9b78-d93bed3732a7";
        };
      };
      hostPackages = with pkgs; [
        bash
        coreutils
        curl
        gawk
        gnused
        nodejs
        wget
        nix
      ];
      secrets.server.connections.default.token_url = config.sops.secrets."forgejo/runner-token".path;
    };
  };

  # OIDC (Pocket ID) is configured in the admin UI, not Nix (it lives in the
  # DB): Site Administration -> Authentication Sources. Scopes "openid email
  # profile", discovery URL https://pocket-id.internal.rutrum.net/.well-known/openid-configuration,
  # callback https://forgejo.internal.rutrum.net/user/oauth2/PocketID/callback.
}
