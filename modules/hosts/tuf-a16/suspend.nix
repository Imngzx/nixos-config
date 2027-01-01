{
  flake.modules.nixos.host-tuf-a16 =
    { lib, pkgs, ... }:
    let
      # Idempotently disable spurious ACPI wakeup sources (RTX 5060/HDMI GPP0, Ethernet GPP2,
      # AMD USB XHC0/1/3/4) so s2idle doesn't immediately wake on AC + external HDMI.
      disableSpuriousWakeup = pkgs.writeShellApplication {
        name = "disable-spurious-acpi-wakeup";
        runtimeInputs = [ pkgs.gnugrep ];
        text = ''
          for dev in GPP0 GPP2 XHC0 XHC1 XHC3 XHC4; do
            if grep -q "^''${dev}[[:space:]].*\*enabled" /proc/acpi/wakeup; then
              printf '%s\n' "$dev" > /proc/acpi/wakeup
            fi
          done
        '';
      };
    in
    {
      # ============================================================================
      # s2idle Suspend & Spurious ACPI Wakeup Fixes (FA608UM)
      # ============================================================================

      # Prevent AMD GPIO 16 (`AMDI0030:00`, IRQ 31 / `pinctrl_amd` IRQ 7) from
      # immediately waking `s2idle` when plugged into AC + external HDMI.
      boot.kernelParams = [ "gpiolib_acpi.ignore_wake=AMDI0030:00@16" ];

      # Disable spurious ACPI wakeup triggers (GPU/HDMI GPP0, Ethernet GPP2, USB XHC*)
      systemd.services.disable-spurious-acpi-wakeup = {
        description = "Disable spurious ACPI wakeup sources for reliable s2idle suspend";
        wantedBy = [ "multi-user.target" ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          ExecStart = lib.getExe disableSpuriousWakeup;
        };
      };
    };
}
