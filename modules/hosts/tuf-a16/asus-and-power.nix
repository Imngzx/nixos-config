{
  flake.modules.nixos.host-tuf-a16 =
    { lib, pkgs, ... }:
    let
      # Mirrors dian.files/system/keyd/touchpad_toggle.sh (ASUS WMI Fn+F10 -> f21)
      touchpadToggle = pkgs.writeShellScript "touchpad-toggle" ''
        set -euo pipefail

        TOUCHPAD_PATH=$(${pkgs.findutils}/bin/find /sys/devices -name "inhibited" -path "*input*" 2>/dev/null | while read -r f; do
          name_file="''${f%/*}/name"
          if [[ -f "$name_file" ]] && ${pkgs.gnugrep}/bin/grep -qi touchpad "$name_file"; then
            echo "$f"
            break
          fi
        done | ${pkgs.coreutils}/bin/head -1)

        if [[ -z "$TOUCHPAD_PATH" ]] || [[ ! -f "$TOUCHPAD_PATH" ]]; then
          ${pkgs.util-linux}/bin/logger -t "keyd-touchpad" "Touchpad inhibited file not found"
          exit 1
        fi

        CURRENT=$(cat "$TOUCHPAD_PATH")
        if [[ "$CURRENT" = "0" ]]; then
          echo 1 > "$TOUCHPAD_PATH"
          ${pkgs.util-linux}/bin/logger -t "keyd-touchpad" "Touchpad disabled"
        else
          echo 0 > "$TOUCHPAD_PATH"
          ${pkgs.util-linux}/bin/logger -t "keyd-touchpad" "Touchpad enabled"
        fi
      '';

      # Root-owned helper for 3-tier CPU power/frequency tuning on FA608UM:
      #   - `battery`: 18W PL1 / 25W PL2 via asus-armoury (falls back to 3.0 GHz cap if -EBUSY)
      #   - `cap`/`gaming`: 40W PL1 / 50W PL2 via asus-armoury + 4.2 GHz frequency cap
      #   - `reset`: restores full unlocked clocks & default PPT for `balanced` compiling
      cpuFreqCap = pkgs.writeShellScriptBin "cpu-freq-cap" ''
        set -euo pipefail

        ARMOURY="/sys/class/firmware-attributes/asus-armoury/attributes"

        try_set_ppt() {
          local pl1="$1"
          local pl2="$2"
          local ok=0
          if [[ -w "$ARMOURY/ppt_pl1_spl/current_value" ]]; then
            if echo "$pl1" > "$ARMOURY/ppt_pl1_spl/current_value" 2>/dev/null; then
              ok=1
            fi
          fi
          if [[ -w "$ARMOURY/ppt_pl2_sppt/current_value" ]]; then
            echo "$pl2" > "$ARMOURY/ppt_pl2_sppt/current_value" 2>/dev/null || true
          fi
          return $(( ok == 1 ? 0 : 1 ))
        }

        reset_ppt() {
          for attr in ppt_pl1_spl ppt_pl2_sppt; do
            if [[ -r "$ARMOURY/$attr/default_value" && -w "$ARMOURY/$attr/current_value" ]]; then
              cat "$ARMOURY/$attr/default_value" > "$ARMOURY/$attr/current_value" 2>/dev/null || true
            fi
          done
        }

        set_max_freq() {
          local khz="$1"
          for f in /sys/devices/system/cpu/cpu*/cpufreq/scaling_max_freq; do
            echo "$khz" > "$f"
          done
        }

        reset_max_freq() {
          for f in /sys/devices/system/cpu/cpu*/cpufreq/scaling_max_freq; do
            cat "''${f%scaling_max_freq}cpuinfo_max_freq" > "$f"
          done
        }

        case "''${1:-}" in
          battery)
            if ! try_set_ppt 18 25; then
              set_max_freq 3000000
            fi
            ;;
          cap|gaming)
            try_set_ppt 40 50 || true
            set_max_freq 4200000
            ;;
          reset)
            reset_ppt
            reset_max_freq
            ;;
          *)
            echo "Usage: $0 {battery|cap|gaming|reset}" >&2
            exit 1
            ;;
        esac
      '';
    in
    {
      # ============================================================================
      # ASUS Firmware (`asus-armoury` mainline 6.19+) & Hybrid PPD + asusd Power
      # ============================================================================

      services = {
        # --- 1. Power Profiles Daemon (owns quiet / balanced / performance + EPP) ---
        # Noctalia, Umbriel, and GameMode talk to PPD over D-Bus.
        power-profiles-daemon.enable = true;
        upower.enable = true;

        # --- 2. asusd (ASUS-only controls: battery limit, Aura RGB, fan curves, TDP) ---
        # Disable asusd's own profile auto-switching so it never races with PPD.
        # Schema matches OpenGamingCollective/asusctl 6.5.0 (`asusd/src/config.rs`).
        asusd = {
          enable = true;
          asusdConfig.text = ''
            (
                charge_control_end_threshold: 80,
                base_charge_control_end_threshold: 80,
                disable_nvidia_powerd_on_battery: true,
                ac_command: "",
                bat_command: "",
                platform_profile_linked_epp: false,
                platform_profile_on_battery: Quiet,
                change_platform_profile_on_battery: false,
                platform_profile_on_ac: Balanced,
                change_platform_profile_on_ac: false,
                profile_quiet_epp: Power,
                profile_balanced_epp: BalancePower,
                profile_custom_epp: Performance,
                profile_performance_epp: Performance,
                ac_profile_tunings: {},
                dc_profile_tunings: {},
                armoury_settings: {
                    PanelOverdrive: 1,
                },
            )
          '';
        };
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

      # Wire 4.2 GHz CPU freq cap into Feral GameMode hooks for FA608UM
      programs.gamemode.settings.custom = {
        start = "/run/wrappers/bin/sudo /usr/local/bin/cpu-freq-cap cap";
        end = "/run/wrappers/bin/sudo /usr/local/bin/cpu-freq-cap reset";
      };

      # ASUS-specific keyd hotkeys: Fn+F10 touchpad toggle (`f21`) & TUF A16 Copilot key
      services.keyd.keyboards.default.settings = {
        main.f21 = "command(${touchpadToggle})";
        "meta+shift".f23 = "rightmeta";
      };

      # Allow keyd's f21 touchpad-toggle command to write `/sys/devices/.../inhibited`
      # without relaxing NoNewPrivileges / RestrictSUIDSGID hardening
      systemd.services.keyd.serviceConfig = {
        ProtectKernelTunables = lib.mkForce false;
        ReadWritePaths = [ "/sys/devices" ];
      };

      security.sudo.extraRules = [
        {
          groups = [ "wheel" ];
          commands =
            builtins.concatMap
              (arg: [
                {
                  command = "/usr/local/bin/cpu-freq-cap ${arg}";
                  options = [ "NOPASSWD" ];
                }
                {
                  command = "${cpuFreqCap}/bin/cpu-freq-cap ${arg}";
                  options = [ "NOPASSWD" ];
                }
              ])
              [
                "battery"
                "cap"
                "gaming"
                "reset"
              ];
        }
      ];
    };
}
