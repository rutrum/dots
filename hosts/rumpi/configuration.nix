# Edit this configuration file to define what should be installed on
# your system. Help is available in the configuration.nix(5) man page, on
# https://search.nixos.org/options and in the NixOS manual (`nixos-help`).
{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
{
  imports = [
    inputs.self.nixosModules.system
    ./hardware-configuration.nix
    ./octoprint.nix
  ];

  networking.hostName = "rumpi";

  # TODO: configure syncthing for sharing gcode files

  # Use the extlinux boot loader. (NixOS wants to enable GRUB by default)
  boot.loader.grub.enable = false;
  # Enables the generation of /boot/extlinux/extlinux.conf
  boot.loader.generic-extlinux-compatible.enable = true;

  # Pick only one of the below networking options.
  # networking.wireless.enable = true;  # Enables wireless support via wpa_supplicant.
  networking.networkmanager.enable = true; # Easiest to use and most distros use this by default.

  users.users.rutrum.packages = with pkgs; [
    neovim
    git
    home-manager
    # probably won't use home-manager, so define necessary packages here
  ];

  # TODO: force this, since compiling on rpi is awful
  environment.systemPackages = with pkgs; [
    libraspberrypi # for vcgencmd, used by octoprint
  ];

  services.openssh.enable = true;

  networking.firewall.enable = false;

  # 26.11 asserts that flatpak requires xdg.portal, which only desktop hosts
  # enable. rumpi is headless, so drop the shared module's flatpak instead.
  services.flatpak.enable = lib.mkForce false;

  # This option defines the first version of NixOS you have installed on this particular machine,
  # and is used to maintain compatibility with application data (e.g. databases) created on older NixOS versions.
  #
  # Most users should NEVER change this value after the initial install, for any reason,
  # even if you've upgraded your system to a new NixOS release.
  #
  # This value does NOT affect the Nixpkgs version your packages and OS are pulled from,
  # so changing it will NOT upgrade your system.
  #
  # This value being lower than the current NixOS release does NOT mean your system is
  # out of date, out of support, or vulnerable.
  #
  # Do NOT change this value unless you have manually inspected all the changes it would make to your configuration,
  # and migrated your data accordingly.
  #
  # For more information, see `man configuration.nix` or https://nixos.org/manual/nixos/stable/options#opt-system.stateVersion .
  system.stateVersion = "23.11"; # Did you read the comment?
}
