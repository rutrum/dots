{
  pkgs,
  inputs,
  ...
}:
{
  # Base system config for all NixOS configurations

  # TODO: create wayland/xorg/DE modules

  imports = [
    inputs.sops-nix.nixosModules.sops
    inputs.flatpaks.nixosModules.default
    ./syncthing.nix
  ];

  sops.defaultSopsFile = ../../secrets/secrets.yaml;
  sops.defaultSopsFormat = "yaml";
  sops.age.keyFile = "/home/rutrum/.config/sops/age/keys.txt";

  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];

    # allow rutrum to import unsigned store paths (needed for --build-host, which
    # ships an unsigned .drv to rumnas and copies the unsigned result back).
    # rutrum already has root via sudo/wheel, so this is not a real escalation.
    extra-trusted-users = [ "rutrum" ];

    # local binary cache: harmonia on rumnas. Reached over the tailnet so it
    # works for both LAN and VPN clients without opening :9999 on the firewall.
    extra-substituters = [
      "http://rumnas.lynx-chromatic.ts.net:9999"
    ];
    trusted-public-keys = [
      # cache signing key (literally named "key-name"), served by harmonia
      "key-name:tXEK2NB+ic7kY8f+FgQ2kqZ/aY8HLuDdLsvKB68cuKU="
    ];

    # if the cache is ever unreachable, build locally instead of failing
    fallback = true;
  };

  virtualisation = {
    containers.enable = true;
    podman = {
      enable = true;
      dockerCompat = true;
    };
  };

  services = {
    tailscale.enable = true;
    mullvad-vpn = {
      enable = true;
      gui.enable = true;
    };
    flatpak = {
      enable = true;
      runWithoutGui = false;
    };
  };

  fonts.fontDir.enable = true;

  # networking
  networking.networkmanager.enable = true;
  systemd.services.NetworkManager-ensure-profiles.after = [ "NetworkManager.service" ];

  users.users.rutrum = {
    # uid = 1000; break flatpak and my internet bandwidth
    isNormalUser = true;
    description = "rutrum";
    extraGroups = [
      "networkmanager"
      "wheel"
      "docker"
      "podman"
    ];
  };

  environment.systemPackages = with pkgs; [
    # bare minimum to deploy a configuration
    neovim
    git
    home-manager
    isd
  ];

  programs.nix-ld.enable = true;
  programs.fuse.enable = true;

  # Locale settings
  time.timeZone = "America/Indiana/Indianapolis";
  i18n.defaultLocale = "en_US.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "en_US.UTF-8";
    LC_IDENTIFICATION = "en_US.UTF-8";
    LC_MEASUREMENT = "en_US.UTF-8";
    LC_MONETARY = "en_US.UTF-8";
    LC_NAME = "en_US.UTF-8";
    LC_NUMERIC = "en_US.UTF-8";
    LC_PAPER = "en_US.UTF-8";
    LC_TELEPHONE = "en_US.UTF-8";
    LC_TIME = "en_US.UTF-8";
  };

  # Configure keymap in X11
  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };
}
