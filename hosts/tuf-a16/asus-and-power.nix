{
  pkgs,
  ...
}:
let
  # Root-owned helper for Feral GameMode hooks (caps CPU to 4.2 GHz during gaming
  # without fighting PPD's platform_profile / amd_pstate EPP).
  cpuFreqCap = pkgs.writeShellScriptBin "cpu-freq-cap" ''
    set -euo pipefail

    case "''${1:-}" in
      cap)
        for f in /sys/devices/system/cpu/cpu*/cpufreq/scaling_max_freq; do
          echo 4200000 > "$f"
        done
        ;;
      reset)
        for f in /sys/devices/system/cpu/cpu*/cpufreq/scaling_max_freq; do
          cat "''${f%scaling_max_freq}cpuinfo_max_freq" > "$f"
        done
        ;;
      *)
        echo "Usage: $0 {cap|reset}" >&2
        exit 1
        ;;
    esac
  '';
in
{
  # ============================================================================
  # ASUS Firmware (`asus-armoury` mainline 6.19+) & Hybrid PPD + asusd Power
  # ============================================================================

  # --- 1. Power Profiles Daemon (owns quiet / balanced / performance + EPP) ---
  # Noctalia, Umbriel, and GameMode talk to PPD over D-Bus.
  services.power-profiles-daemon.enable = true;
  services.upower.enable = true;

  # --- 2. asusd (ASUS-only controls: battery limit, Aura RGB, fan curves, TDP) ---
  # Disable asusd's own profile auto-switching so it never races with PPD.
  services.asusd = {
    enable = true;
    asusdConfig.text = ''
      (
          charge_control_end_threshold: 80,
          panel_od: false,
          disable_nvidia_powerd_on_battery: true,
          ac_command: "",
          bat_command: "",
          platform_policy_linked_epp: false,
          platform_policy_on_battery: Quiet,
          change_platform_policy_on_battery: false,
          platform_policy_on_ac: Balanced,
          change_platform_policy_on_ac: false,
          profile_quiet_epp: Power,
          profile_balanced_epp: BalancePower,
          profile_performance_epp: Performance,
      )
    '';
  };

  environment.systemPackages = [
    pkgs.asusctl # Includes both `asusctl` and `rog-control-center`
    cpuFreqCap
  ];

  # Expose `/run/current-system/sw/bin/cpu-freq-cap` and symlink at `/usr/local/bin/cpu-freq-cap`
  # so existing `~/.config/gamemode.ini` works unchanged, with NOPASSWD sudoers rule.
  systemd.tmpfiles.rules = [
    "L+ /usr/local/bin/cpu-freq-cap - - - - ${cpuFreqCap}/bin/cpu-freq-cap"
  ];

  security.sudo.extraRules = [
    {
      groups = [ "wheel" ];
      commands = [
        {
          command = "/usr/local/bin/cpu-freq-cap cap";
          options = [ "NOPASSWD" ];
        }
        {
          command = "/usr/local/bin/cpu-freq-cap reset";
          options = [ "NOPASSWD" ];
        }
        {
          command = "${cpuFreqCap}/bin/cpu-freq-cap cap";
          options = [ "NOPASSWD" ];
        }
        {
          command = "${cpuFreqCap}/bin/cpu-freq-cap reset";
          options = [ "NOPASSWD" ];
        }
      ];
    }
  ];
}
