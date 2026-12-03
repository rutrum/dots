{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
{
  imports = [
    inputs.sops-nix.nixosModules.sops
    ./hardware-configuration.nix
    ./static-sites.nix
    ./nextcloud.nix
    ./paradisus.nix
    ./immich-proxy.nix
  ];

  sops.defaultSopsFile = ../../secrets/nosk.yaml;
  sops.defaultSopsFormat = "yaml";
  sops.age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];

  networking.hostName = "nosk";

  # Basic nix settings
  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    trusted-users = [ "rutrum" ];
  };

  # Locale settings
  time.timeZone = "America/Chicago";
  i18n.defaultLocale = "en_US.UTF-8";

  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      PermitRootLogin = "no";
    };
  };

  # Open ports for HTTP, HTTPS, and webhook
  networking.firewall = {
    enable = true;
    allowedTCPPorts = [
      80 # HTTP
      443 # HTTPS
    ];
    # Tailnet traffic (Caddy -> Immich Public Proxy on rumnas).
    trustedInterfaces = [ "tailscale0" ];
  };

  # Join the tailnet so Caddy can reach the Immich Public Proxy on rumnas
  # (100.73.14.110:3010). Plain client: no exit node, no subnet routes.
  # Authenticate once with `tailscale up` (state persists in /var/lib/tailscale).
  services.tailscale = {
    enable = true;
    openFirewall = true; # UDP 41641, lets peers connect directly instead of via DERP
  };

  users.users.rutrum = {
    isNormalUser = true;
    extraGroups = [ "wheel" ];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIb4sr8jfAagDEYJQg1Xa9WN1i+jQFzEnSvU/e1X4oed rutrum@rumtower"
    ];
  };

  security.sudo.wheelNeedsPassword = false;

  # Add caddy user to webhook group for file permissions
  users.users.caddy.extraGroups = [ "webhook" ];

  # System packages
  environment.systemPackages = with pkgs; [
    git
    neovim
    hugo
    zola
  ];

  # From nixos-infect

  # Workaround for https://github.com/NixOS/nix/issues/8502
  services.logrotate.checkConfig = false;

  boot.tmp.cleanOnBoot = true;
  zramSwap.enable = true;
  networking.domain = "";
  system.stateVersion = "23.11";
}
