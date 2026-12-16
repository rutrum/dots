{
  config,
  pkgs,
  inputs,
  ...
}:
{
  imports = [
    inputs.self.nixosModules.system
    inputs.self.nixosModules.desktop
    inputs.nix-fonts.nixosModules.default
    inputs.pipances.nixosModules.pipances
    ./hardware-configuration.nix

    # monitoring
    ./prometheus.nix
    ./poweroff.nix

    # Standalone LocalAI server on the RTX 4070. Its models are published to
    # consumers through the LiteLLM gateway on rumnas. Not a P2P worker.
    ./local-ai.nix

    ./storage.nix
    ./borg.nix

    inputs.self.nixosModules.gaming
    inputs.self.nixosModules.controller
    inputs.self.nixosModules.nvidia
    inputs.self.nixosModules.mouse
    inputs.self.nixosModules.qmk
    inputs.self.nixosModules.printing
    inputs.self.nixosModules.alloy
  ];

  networking.hostName = "rumtower";

  services.syncthing = {
    enable = true;
    user = "rutrum";
    dataDir = "/home/rutrum/sync";
    openDefaultPorts = true;

    settings.folders.notes.path = "/mnt/barracuda/notes";
  };

  networking.hosts."192.168.50.3" = [
    "rumnas"
    "rum.internal"
  ];

  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
    settings = {
      Policy = {
        AutoEnable = true;
      };
    };
  };

  services = {
    pipances = {
      enable = true;
      package = inputs.pipances.packages.x86_64-linux.pipances;
      port = 10555;
    };

    displayManager.sddm.enable = true;
    displayManager.sddm.wayland.enable = true;
    desktopManager.plasma6.enable = true;

    desktopManager.cosmic.enable = true;

    openssh = {
      enable = true;
      settings = {
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
        PermitRootLogin = "no";
        AllowUsers = [
          "rutrum"
          "borg"
        ];
      };
    };

    postgresql = {
      enable = true;
      ensureDatabases = [ "health" ];
      ensureUsers = [
        {
          name = "grafana";
        }
        {
          name = "admin";
          ensureClauses.superuser = true;
        }
      ];
      enableTCPIP = true;
      authentication = ''
        #type  database  DBuser  origin-address   auth-method
        local  all       all                      trust
        host   all       all     100.0.0.0/8      trust       # tailscale
        host   all       all     192.168.50.0/24  trust       # local network
      '';
      initialScript = pkgs.writeText "init-sql-script" ''
        ALTER USER grafana WITH PASSWORD 'grafana';
      '';
    };
    postgresqlBackup = {
      enable = true;
    };

    tailscale = {
      useRoutingFeatures = "server";
      openFirewall = true;
      extraSetFlags = [
        "--advertise-exit-node" # allow clients to route traffic through rumtower
        "--exit-node-allow-lan-access"
        "--advertise-routes=192.168.50.100/32"
      ];
    };
  };

  programs = {
    nix-ld.enable = true;
    xwayland.enable = true;

    wireshark = {
      enable = true;
      package = pkgs.wireshark; # UI application
    };
  };

  # Bootloader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  environment.systemPackages = with pkgs; [
    gnome-tweaks
    gnomeExtensions.tactile
    adwaita-icon-theme
    adwaita-fonts
    cifs-utils # mount samba share
  ];

  sops.secrets."smb/credentials".owner = "root";

  fileSystems = {
    #"/".device = "/dev/nvme0n1";
    "/mnt/barracuda" = {
      device = "/dev/sda";
      fsType = "ext4";
    };

    "/mnt/rumnas" = {
      device = "//rum.internal/homes";
      fsType = "cifs";
      options =
        let
          # uid = config.users.users.rutrum.uid;
          uid = 1000;
          gid = config.users.groups.users.gid;
          creds_path = config.sops.secrets."smb/credentials".path;
          # this line prevents hanging on network split
          automount_opts = "x-systemd.automount,noauto,x-systemd.idle-timeout=60,x-systemd.device-timeout=30s,x-systemd.mount-timeout=30s,soft,user,users";
        in
        [
          "${automount_opts},uid=${toString uid},gid=${toString gid},credentials=${creds_path}"
          "nofail"
        ];
    };
  };

  networking.firewall.enable = false;
  networking.nftables.enable = true;

  # Signal rumnas to run Immich backup when rumtower boots
  systemd.services.signal-rumnas-backup = {
    description = "Signal rumnas to run Immich backup";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];

    serviceConfig = {
      Type = "oneshot";
      User = "rutrum";
    };

    path = with pkgs; [ openssh ];

    script = ''
      ssh -o ConnectTimeout=10 rutrum@rumnas \
        'sudo ${pkgs.systemd}/bin/systemctl start backup-immich-cooldown.service' || true
    '';
  };

  systemd.timers.signal-rumnas-backup = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "2min";
      # Daily poke even without a reboot: the 24h cooldown on rumnas keeps
      # this at most once per day, but a long-uptime rumtower must still
      # trigger the rumnas -> rumtower backup (immich + keep tier).
      OnCalendar = "daily";
      Unit = "signal-rumnas-backup.service";
    };
  };

  nix-fonts = {
    enable = true;
    googleFonts = [
      {
        name = "danfo";
        sha256 = "sha256-MCqvtgh+7qvjNcFkGD1EDgZuzqjpzDCh8GG52Z9wCWM=";
      }
    ];
    dafont = [
      {
        name = "vanilla_whale";
        sha256 = "sha256-Sqca7j6BFkMsUL+REj27B16fTXOnb2m3OlMoHQC08dQ=";
      }
    ];
  };

  system.stateVersion = "23.11";
}
