{
  flake.modules.nixos.host-tuf-a16 = {
    # ============================================================================
    # Intel Wi-Fi 6E AX210 (`iwlwifi` / `iwlmvm`) — Max Power / Low Latency
    # Intentionally keeps power saving permanently disabled per wifi.md.
    # ============================================================================

    boot.extraModprobeConfig = ''
      options iwlwifi power_save=0
      options iwlmvm power_scheme=1
    '';

    # Prevent NetworkManager from re-enabling Wi-Fi power save on connect
    networking.networkmanager.wifi.powersave = false;
  };
}
