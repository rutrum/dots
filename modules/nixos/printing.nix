{
  config,
  pkgs,
  ...
}:
{
  # https://nixos.wiki/wiki/Printing

  # ????
  # TODO: figure out what here is actually necessary
  # this whole thing is a mess
  # printing
  services.avahi.enable = true; # runs the Avahi daemon
  services.avahi.nssmdns4 = true; # enables the mDNS NSS plug-in
  services.avahi.openFirewall = true; # opens the firewall for UDP port 5353

  services.printing = {
    enable = true; # enables printing support via the CUPS daemon
    drivers = with pkgs; [
      hplip
      gutenprint
    ];
  };

  # Scanning via SANE. The HP ENVY 5000 is a driverless eSCL/AirScan device.
  #
  # The in-tree `escl` backend is unreliable with this printer: discovery is
  # intermittent, the firmware rejects jobs with HTTP 409 "Input Settings
  # Mismatch", and it has even been seen dumping the printer's embedded web
  # server HTML into SANE device output. sane-airscan's `airscan` backend
  # talks to the same eSCL endpoint but handles the HP quirks correctly, so we
  # pull it in and disable the built-in escl backend.
  hardware.sane = {
    enable = true;
    extraBackends = [ pkgs.sane-airscan ];
    disabledDefaultBackends = [ "escl" ];
  };
}
