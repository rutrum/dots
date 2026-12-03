{
  pkgs,
  lib,
  inputs,
  config,
  ...
}:
{
  imports = [
    inputs.vpn-confinement.nixosModules.default
    inputs.self.nixosModules.system
    ./hardware-configuration.nix
    ./pins.nix
    ./syncthing.nix
    ./fileserver.nix
    ./cache.nix
    ./openrgb.nix
    ./immich.nix
    ./adguardhome.nix
    ./arr.nix

    # containerized
    ./nocodb.nix
    ./calibre-web.nix
    ./romm.nix
    ./freshrss.nix
    ./homepage.nix
    ./home-assistant.nix
    ./paperless.nix
    ./forgejo.nix
    ./joplin.nix
    ./vikunja.nix
    ./acme.nix

    # monitoring
    ./prometheus.nix
    ./loki.nix

    # backup
    ./borg.nix

    # llms
    ./hermes.nix
    ./local-ai.nix
    ./litellm.nix

    inputs.self.nixosModules.gaming
    inputs.self.nixosModules.controller
    inputs.self.nixosModules.nvidia
    inputs.self.nixosModules.caddy-proxy
    inputs.self.nixosModules.weatherstar
    inputs.self.nixosModules.alloy
    #inputs.self.nixosModules.convertx
  ];

  networking.hostName = "rumnas";

  services = {
    karakeep = {
      enable = false;
      browser.enable = true;
      meilisearch.enable = true;
      extraEnvironment = {
        PORT = "8090";
      };
    };

    grafana = {
      enable = true;
      settings = {
        server = {
          http_addr = "0.0.0.0";
          http_port = 3000;
          domain = "grafana.rum.internal";
        };

        security = {
          allow_embedding = true;
          cookie_samesite = "disabled";
          secret_key = "$__file{${config.sops.secrets."grafana/secret_key".path}}";
        };
      };
    };

    mealie = {
      enable = true;
      port = 9000;
      settings = {
        OPENAI_BASE_URL = "http://local-ai.rum.internal/v1";
        OPENAI_API_KEY = "local-ai-dummy-key";
        OPENAI_MODEL = "gemma-4-12b-it-qat-q4_0";
        OPENAI_WORKERS = "2";
        OPENAI_ENABLE_IMAGE_SERVICES = "true";
      };
    };

    ntfy-sh = {
      enable = true;
      settings = {
        base-url = "http://ntfy.rum.internal";
        listen-http = ":8888";
      };
    };

    tailscale = {
      useRoutingFeatures = "server";
      openFirewall = true;
      extraSetFlags = [
        "--advertise-exit-node"
        "--exit-node-allow-lan-access"
        "--advertise-routes=192.168.50.100/32"
      ];
    };
    jellyfin = {
      enable = true;
      # openFirewall = true; # Caddy-only: reached via jellyfin.rum.internal
    };
    ersatztv = {
      enable = true;
      # openFirewall = true; # Caddy-only
      environment = {
        ETV_UI_PORT = "8409";
      };
    };

    lubelogger = {
      enable = true;
      port = 8084;
      # openFirewall = true; # Caddy-only (binds loopback anyway)
    };

    weatherstar = {
      enable = true;
    };

    #convertx = {
    #enable = true;
    #openFirewall = true;
    #port = 8099;
    #dataDir = "/mnt/raid/services/convertx";
    #environment = {
    #ACCOUNT_REGISTRATION = "false";
    #HTTP_ALLOWED = "true";
    #ALLOW_UNAUTHENTICATED = "false";
    #AUTO_DELETE_EVERY_N_HOURS = "24";
    #};
    #};

    openssh.enable = true;

    caddyProxy = {
      enable = true;
      # domain defaults to "rum.home"
      services = {
        # rumnas services defined in their own files (immich.nix, etc.)
        # services defined here don't have dedicated files on rumnas
        grafana.port = 3000;
        prometheus.port = 9090;
        alertmanager.port = 9093;
        mealie.port = 9000;
        ntfy.port = 8888;
        jellyfin.port = 8096;
        ersatztv.port = 8409;
        lubelogger.port = 8084;
        weatherstar.port = 8086;
        #convertx.port = 8099;
        local-ai.port = 8089;
        hermes-webui.port = 8787;
        "rumnas.local-ai".port = 8089;
        "rumtower.local-ai" = {
          port = 8089;
          host = "rumtower";
        };

        # rumtower services (proxied remotely)
        paperless.port = 8000;
        calibre-web.port = 8083;
        "rumtower.webhooks" = {
          port = 8082;
          host = "rumtower";
        };
        pipances = {
          port = 10555;
          host = "rumtower";
        };
      };
    };

    # Make rum.internal (bare domain) go to Homepage
    caddy.virtualHosts."http://rum.internal".extraConfig = ''
      reverse_proxy localhost:8181
    '';
    caddy.virtualHosts."internal.rutrum.net" = {
      useACMEHost = "internal.rutrum.net";
      extraConfig = "reverse_proxy localhost:8181";
    };

    # Hermes dashboard — override Host & Origin headers so the DNS-rebinding
    # guard and WebSocket origin check on 127.0.0.1 accept requests from Caddy
    caddy.virtualHosts."http://hermes.rum.internal".extraConfig = ''
      reverse_proxy localhost:9119 {
        header_up Host localhost
        header_up Origin http://localhost:9119
      }
    '';
    caddy.virtualHosts."hermes.internal.rutrum.net" = {
      useACMEHost = "internal.rutrum.net";
      extraConfig = ''
        reverse_proxy localhost:9119 {
          header_up Host localhost
          header_up Origin http://localhost:9119
        }
      '';
    };

    xserver = {
      enable = true;
      desktopManager.cinnamon.enable = true;
      displayManager.lightdm.enable = true;
    };
  };

  programs = {
    mosh.enable = true;
  };

  sops.secrets."grafana/secret_key" = {
    owner = "grafana";
    restartUnits = [ "grafana.service" ];
  };

  # stop sleeping/hibernating/suspend
  #systemd.targets.sleep.enable = false;
  #systemd.targets.suspend.enable = false;
  #systemd.targets.hibernate.enable = false;
  #systemd.targets.hybrid-sleep.enable = false;

  # Bootloader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  # Configure network proxy if necessary
  # networking.proxy.default = "http://user:password@proxy:port/";
  # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

  # raid
  fileSystems = {
    "/mnt/raid" = {
      device = "/dev/md127";
      fsType = "btrfs";
    };
  };
  boot.swraid.enable = true;
  boot.swraid.mdadmConf = "PROGRAM /run/current-system/sw/bin/true";

  # Lockdown: only Caddy (:80) + DNS + infrastructure ports are exposed to the
  # LAN/tailnet. All web UIs are reached via *.rum.internal through Caddy.
  networking.firewall = {
    enable = true;
    # Tailnet traffic and the VPN namespace bridge (arr <-> qBittorrent) are trusted.
    trustedInterfaces = [
      "tailscale0"
      "wg-br"
    ];
    # Avoid rp_filter drops with 5 podman bridges + exit-node forwarding.
    checkReversePath = "loose";
    # AdGuard DNS-over-TCP (clients fall back to TCP on large/truncated responses).
    allowedTCPPorts = [ 53 ];
  };

  # Allow rutrum to trigger the backup service via SSH from rumtower
  security.sudo.extraRules = [
    {
      users = [ "rutrum" ];
      commands = [
        {
          command = "${pkgs.systemd}/bin/systemctl start backup-immich-cooldown.service";
          options = [ "NOPASSWD" ];
        }
      ];
    }
  ];

  # Tailscale exit-node/subnet-router throughput tweak. Applied by a
  # NetworkManager dispatcher because networkd-dispatcher only reacts to
  # systemd-networkd, which this host does not run.
  # https://wiki.nixos.org/wiki/Tailscale#Optimize_the_performance_of_subnet_routers_and_exit_nodes
  environment.etc."NetworkManager/dispatcher.d/50-tailscale" = {
    mode = "0755";
    text = ''
      #!/bin/sh
      [ "$1" = "enp39s0" ] || exit 0
      [ "$2" = "up" ] || exit 0
      ${pkgs.ethtool}/bin/ethtool -K enp39s0 rx-udp-gro-forwarding on rx-gro-list off || true
    '';
  };

  services.displayManager.defaultSession = "cinnamon";

  users = {
    users.reolink = {
      isSystemUser = true;
      description = "Account for cameras to save recordings";
      group = "reolink";
      home = "/mnt/raid/reolink";
      shell = pkgs.bashInteractive;
    };
    groups.reolink = { };
    groups.media = { }; # shared group for all media-related services

    users.rutrum.extraGroups = [
      "media"
      "paperless"
      "hermes"
    ];

    users.jellyfin.extraGroups = [ "media" ];
  };

  environment.systemPackages = with pkgs; [
    ethtool # for tailscale optimization
    jellyfin-ffmpeg
    beets
  ];

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "23.11"; # Did you read the comment?
}
