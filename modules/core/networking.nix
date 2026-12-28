{
  nixos.base = {
    networking = {
      networkmanager = {
        enable = true;
        dns = "systemd-resolved";
      };
      firewall.enable = true;
    };

    # --- Cloudflare DNS-over-TLS (mirrors dian.files/system/systemd-resolved/cloudflare.conf) ---
    services.resolved = {
      enable = true;
      settings.Resolve = {
        DNS = [
          "1.1.1.1"
          "1.0.0.1"
          "2606:4700:4700::1111"
          "2606:4700:4700::1001"
        ];
        FallbackDNS = [
          "1.1.1.2"
          "1.0.0.2"
        ];
        Domains = [ "~." ];
        DNSSEC = "allow-downgrade";
        DNSOverTLS = "yes";
      };
    };
  };
}
