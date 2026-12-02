{
  # Public entry point for family photo sharing. Reaches the Immich Public
  # Proxy on rumnas over the tailnet; Immich itself is never exposed. Requires
  # a DNS A/AAAA record for photos.rutrum.net pointing at this host.
  services.caddy.virtualHosts."photos.rutrum.net".extraConfig = ''
    reverse_proxy http://100.73.14.110:3010
  '';
}
