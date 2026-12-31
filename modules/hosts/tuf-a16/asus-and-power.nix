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
            if ! try_set_ppt 20 40; then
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

      # Event-driven PPD profile watcher: applies per-profile CPU PPT limits & boost
      #   - `power-saver`:  20W PL1 / 40W peak (PL2/PL3), boost off
      #   - `balanced`:     40W PL1 / 60W peak (PL2/PL3), boost on
      #   - `performance`:  50W PL1 / 70W peak (PL2/PL3), boost on (PPD sets EPP performance)
      # Re-applies on boot, PPD ActiveProfile changes, AC/DC transitions, and resume from sleep.
      ppdPowerTuning = pkgs.writeShellScript "ppd-power-tuning" ''
        set -euo pipefail

        ARMOURY="/sys/class/firmware-attributes/asus-armoury/attributes"
        GLOBAL_BOOST="/sys/devices/system/cpu/cpufreq/boost"
        PPCTL="${pkgs.power-profiles-daemon}/bin/powerprofilesctl"
        DBUS_MON="${pkgs.dbus}/bin/dbus-monitor"
        SLEEP="${pkgs.coreutils}/bin/sleep"

        set_boost() {
          local val="$1"
          # Keep global boost=1 so power-profiles-daemon can write per-policy boost without -EINVAL
          if [[ -w "$GLOBAL_BOOST" ]]; then
            printf '1\n' > "$GLOBAL_BOOST" 2>/dev/null || true
          fi
          for f in /sys/devices/system/cpu/cpufreq/policy*/boost; do
            [[ -w "$f" ]] && printf '%s\n' "$val" > "$f" 2>/dev/null || true
          done
        }

        set_ppt_clamped() {
          local attr="$1"
          local target="$2"
          local dir="$ARMOURY/$attr"
          [[ -w "$dir/current_value" ]] || return 0

          local val="$target"
          local min="" max=""
          [[ -r "$dir/min_value" ]] && min=$(< "$dir/min_value")
          [[ -r "$dir/max_value" ]] && max=$(< "$dir/max_value")

          if [[ "$min" =~ ^[0-9]+$ ]] && (( val < min )); then
            val="$min"
          fi
          if [[ "$max" =~ ^[0-9]+$ ]] && (( val > max )); then
            val="$max"
          fi

          if ! printf '%s\n' "$val" > "$dir/current_value" 2>/dev/null; then
            echo "ppd-power-tuning: failed to write $attr=$val" >&2
          fi
        }

        apply_profile() {
          local profile="$1"
          local pl1 pl2 pl3 boost
          case "$profile" in
            power-saver)
              pl1=20; pl2=40; pl3=40; boost=0
              ;;
            balanced)
              pl1=40; pl2=60; pl3=60; boost=1
              ;;
            performance)
              pl1=50; pl2=70; pl3=70; boost=1
              ;;
            *)
              return 0
              ;;
          esac

          set_ppt_clamped ppt_pl1_spl "$pl1"
          set_ppt_clamped ppt_pl2_sppt "$pl2"
          set_ppt_clamped ppt_pl3_fppt "$pl3"
          set_boost "$boost"

          echo "ppd-power-tuning: applied profile=$profile (PL1=''${pl1}W PL2=''${pl2}W PL3=''${pl3}W boost=$boost)"
        }

        apply_current() {
          local profile=""
          profile=$("$PPCTL" get 2>/dev/null || true)
          if [[ -n "$profile" ]]; then
            apply_profile "$profile"
            return 0
          fi
          return 1
        }

        # Wait briefly for power-profiles-daemon D-Bus readiness at boot
        for _ in 1 2 3 4 5 6 7 8 9 10; do
          if apply_current; then
            break
          fi
          "$SLEEP" 0.5
        done

        # Single zero-polling D-Bus monitor for PPD profile changes, AC/DC plug/unplug, and sleep resume
        in_prepare_for_sleep=0
        "$DBUS_MON" --system \
          "type='signal',interface='org.freedesktop.DBus.Properties',member='PropertiesChanged',path='/org/freedesktop/UPower/PowerProfiles'" \
          "type='signal',interface='org.freedesktop.DBus.Properties',member='PropertiesChanged',path='/org/freedesktop/UPower'" \
          "type='signal',interface='org.freedesktop.login1.Manager',member='PrepareForSleep'" | while IFS= read -r line; do
          if [[ "$line" == *"member=PrepareForSleep"* ]]; then
            in_prepare_for_sleep=1
          elif (( in_prepare_for_sleep == 1 )) && [[ "$line" == *"boolean false"* ]]; then
            in_prepare_for_sleep=0
            "$SLEEP" 1
            apply_current || true
          elif (( in_prepare_for_sleep == 1 )) && [[ "$line" == *"boolean true"* ]]; then
            in_prepare_for_sleep=0
          elif [[ "$line" == *'string "ActiveProfile"'* || "$line" == *'string "OnBattery"'* ]]; then
            "$SLEEP" 0.3
            apply_current || true
          fi
        done
      '';

      # Idempotently disable spurious ACPI wakeup sources (RTX 5060/HDMI GPP0, Ethernet GPP2,
      # AMD USB XHC0/1/3/4) so s2idle doesn't immediately wake on AC + external HDMI.
      disableSpuriousWakeup = pkgs.writeShellScript "disable-spurious-acpi-wakeup" ''
        set -euo pipefail
        for dev in GPP0 GPP2 XHC0 XHC1 XHC3 XHC4; do
          if ${pkgs.gnugrep}/bin/grep -q "^''${dev}[[:space:]].*\*enabled" /proc/acpi/wakeup; then
            printf '%s\n' "$dev" > /proc/acpi/wakeup
          fi
        done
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

      environment = {
        # asusctl 6.5.0's bundled aura_support.ron lacks FA608UMI and falls back to Static only.
        # Note: nixpkgs `services.asusd.userLedModesConfig` writes the older hyphenated path
        # `asusd-user-ledmodes.ron`, whereas asusd 6.5.0 reads `asusd_user_ledmodes.ron`.
        etc."asusd/asusd_user_ledmodes.ron".text = ''
          ([
              (
                  device_name: "FA608UMI",
                  product_id: "",
                  layout_name: "fa608",
                  basic_modes: [Static, Breathe, RainbowCycle, Pulse],
                  basic_zones: [],
                  advanced_type: r#None,
                  power_zones: [Keyboard],
              ),
          ])
        '';

        systemPackages = [
          pkgs.asusctl # Includes both `asusctl` and `rog-control-center`
          cpuFreqCap
        ];
      };

      # Expose `/run/current-system/sw/bin/cpu-freq-cap` and symlink at `/usr/local/bin/cpu-freq-cap`
      # so existing `~/.config/gamemode.ini` works unchanged, with NOPASSWD sudoers rule.
      systemd.tmpfiles.rules = [
        "L+ /usr/local/bin/cpu-freq-cap - - - - ${cpuFreqCap}/bin/cpu-freq-cap"
      ];

      # Windows Dynamic Lighting (HID LampArray) leaves the FA608 ITE51368 (0B05:19B6)
      # I2C-HID keyboard controller out of autonomous/EC mode across reboots, disabling
      # both asusctl and Fn backlight keys. Send feature report 0x46=1 (70,1) on boot.
      systemd.services.asus-kbd-autonomous-mode = {
        description = "Restore ASUS FA608 ITE51368 keyboard controller to autonomous EC mode";
        after = [ "asusd.service" ];
        wantedBy = [ "multi-user.target" ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          ExecStart = "${pkgs.hidapitester}/bin/hidapitester --vidpid 0B05/19B6 --open --send-feature 70,1";
        };
      };

      # Disable spurious ACPI wakeup triggers (GPU/HDMI GPP0, Ethernet GPP2, USB XHC*)
      systemd.services.disable-spurious-acpi-wakeup = {
        description = "Disable spurious ACPI wakeup sources for reliable s2idle suspend";
        wantedBy = [ "multi-user.target" ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          ExecStart = "${disableSpuriousWakeup}";
        };
      };

      # Watch power-profiles-daemon over D-Bus to apply per-profile CPU PPT + boost
      systemd.services.ppd-power-tuning = {
        description = "Apply ASUS CPU PPT wattage and boost per power-profiles-daemon profile";
        after = [ "dbus.service" ];
        wants = [ "dbus.service" ];
        wantedBy = [ "multi-user.target" ];
        serviceConfig = {
          Type = "simple";
          ExecStart = "${ppdPowerTuning}";
          Restart = "on-failure";
          RestartSec = "3s";
          NoNewPrivileges = true;
          PrivateTmp = true;
          PrivateNetwork = true;
          ProtectHome = true;
        };
      };

      # Wire 4.2 GHz CPU freq cap into Feral GameMode hooks for FA608UM
      programs.gamemode.settings.custom = {
        start = "/run/wrappers/bin/sudo /usr/local/bin/cpu-freq-cap cap";
        end = "/run/wrappers/bin/sudo /usr/local/bin/cpu-freq-cap reset";
      };

      # ASUS-specific keyd hotkeys: Fn+F10 touchpad toggle (`f21`) & TUF A16 Copilot key.
      # On FA608UMI, Fn+F10 also emits a synthetic LeftCtrl+LeftMeta+0x76 (F24) chord on
      # atkbd; absorb it in `lctrl_absorb` / `meta` so `leftcontrol = capslock` never fires.
      services.keyd.keyboards.default.settings = {
        main = {
          f21 = "command(${touchpadToggle})";
          f24 = "noop";
          leftcontrol = lib.mkForce "overload(lctrl_absorb, capslock)";
        };
        lctrl_absorb = {
          leftmeta = "noop";
          f24 = "noop";
        };
        meta = {
          leftcontrol = "noop";
          f24 = "noop";
        };
        "meta+shift".f23 = "rightmeta";
      };

      # Map Fn+F10's synthetic atkbd scancode 0x76 to F24 instead of systemd's `reserved`
      # so atkbd stops logging "Unknown key pressed (code 0x76)"; keyd drops `f24` above.
      services.udev.extraHwdb = ''
        evdev:atkbd:dmi:bvn*:bvr*:bd*:svnASUS:pnTUFGamingA16*:*
         KEYBOARD_KEY_76=f24
      '';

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
