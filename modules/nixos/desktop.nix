{
  pkgs,
  ...
}:
{
  # Graphical-host extras: VPN client with GUI, flatpak, font infrastructure.
  # Import this from hosts that have a desktop (or otherwise want these);
  # headless hosts (saibaman, rumpi) should not.

  services = {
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

  # 26.11 asserts that flatpak requires xdg.portal; the gtk portal is the
  # common base (desktop environments add their own on top).
  # config.common.default = "*" keeps the pre-1.17 behaviour of picking the
  # first portal implementation in lexicographical order, silencing the
  # xdg-desktop-portal evaluation warning.
  xdg.portal = {
    enable = true;
    extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
    config.common.default = "*";
  };
}
