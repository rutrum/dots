{ ... }: {
  services.caddyProxy.services.adguard.port = 3001;

  services.adguardhome = {
    enable = true;
    openFirewall = false; # Caddy-only: web UI via adguard.rum.internal; DNS port 53 opened explicitly below
    mutableSettings = false;
    host = "0.0.0.0";
    port = 3001;
    settings = {
      dns = {
        bind_hosts = [
          "192.168.50.3" # LAN
          "100.73.14.110" # Tailscale
        ];
        port = 53;
        bootstrap_dns = [
          "9.9.9.9" # Quad9
          "208.67.222.222" # OpenDNS
        ];
      };
      user_rules = [
        # LAN clients get LAN IP
        "||rum.internal^$dnsrewrite=NOERROR;A;192.168.50.3,client=192.168.50.0/24"
        "||*.rum.internal^$dnsrewrite=NOERROR;A;192.168.50.3,client=192.168.50.0/24"
        # Tailscale clients get Tailscale IP
        "||rum.internal^$dnsrewrite=NOERROR;A;100.73.14.110,client=100.0.0.0/8"
        "||*.rum.internal^$dnsrewrite=NOERROR;A;100.73.14.110,client=100.0.0.0/8"

        # Public HTTPS namespace (real Let's Encrypt cert via DNS-01).
        # Same split-horizon treatment: LAN -> .3, tailnet -> Tailscale IP.
        # Tailscale split-DNS forwards *.internal.rutrum.net here, so the
        # tailnet rule is what answers remote clients.
        "||internal.rutrum.net^$dnsrewrite=NOERROR;A;192.168.50.3,client=192.168.50.0/24"
        "||*.internal.rutrum.net^$dnsrewrite=NOERROR;A;192.168.50.3,client=192.168.50.0/24"
        "||internal.rutrum.net^$dnsrewrite=NOERROR;A;100.73.14.110,client=100.0.0.0/8"
        "||*.internal.rutrum.net^$dnsrewrite=NOERROR;A;100.73.14.110,client=100.0.0.0/8"
      ];
    };
  };

  networking.firewall = {
    # Web UI is Caddy-only (adguard.rum.internal -> 3001); TCP 53 kept for
    # DNS-over-TCP fallback (large/truncated responses).
    allowedTCPPorts = [ 53 ]; # dns over tcp
    allowedUDPPorts = [ 53 ]; # dns
  };
}
