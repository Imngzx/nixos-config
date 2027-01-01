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

      # Single source of truth for ASUS CPU PPT limits & per-policy boost (serialized via flock).
      #   - Gaming active (`/run/ppd-power-tuning-gaming`): 40W PL1 / 50W peak, boost on
      #   - `power-saver`:  15W PL1 / 35W peak (firmware floor), boost off
      #   - `balanced`:     40W PL1 / 60W peak (PL2/PL3), boost on
      #   - `performance`:  60W PL1 / 75W sPPT / 80W fPPT, boost on (PPD sets EPP performance)
      ppdApplyPower = pkgs.writeShellScript "ppd-apply-power" ''
        set -euo pipefail

        ARMOURY="/sys/class/firmware-attributes/asus-armoury/attributes"
        GLOBAL_BOOST="/sys/devices/system/cpu/cpufreq/boost"
        GAMING_FLAG="/run/ppd-power-tuning-gaming"
        LOCK_FILE="/run/ppd-power-tuning.lock"
        PPCTL="${pkgs.power-profiles-daemon}/bin/powerprofilesctl"

        exec 9>"$LOCK_FILE"
        ${pkgs.util-linux}/bin/flock 9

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

        local_mode=""
        pl1="" pl2="" pl3="" boost=""
        if [[ -f "$GAMING_FLAG" ]]; then
          local_mode="gaming"
          pl1=40; pl2=50; pl3=50; boost=1
        else
          local_mode=$("$PPCTL" get 2>/dev/null || true)
          case "$local_mode" in
            power-saver)
              pl1=15; pl2=35; pl3=35; boost=0
              ;;
            balanced)
              pl1=40; pl2=60; pl3=60; boost=1
              ;;
            performance)
              pl1=60; pl2=75; pl3=80; boost=1
              ;;
            *)
              exit 1
              ;;
          esac
        fi

        set_ppt_clamped ppt_pl1_spl "$pl1"
        set_ppt_clamped ppt_pl2_sppt "$pl2"
        set_ppt_clamped ppt_pl3_fppt "$pl3"
        set_boost "$boost"

        echo "ppd-power-tuning: applied mode=$local_mode (PL1=''${pl1}W PL2=''${pl2}W PL3=''${pl3}W boost=$boost)"
      '';

      # Root-owned helper for CPU frequency & gaming PPT coordination on FA608UM:
      #   - `battery`: clears gaming override and re-applies PPD PPT (falls back to 3.0 GHz cap if armoury unavailable)
      #   - `cap`/`gaming`: marks gaming active (40W PL1 / 50W peak via ppdApplyPower) + 4.2 GHz frequency cap
      #   - `reset`: clears gaming override, restores unlocked clocks, and re-applies active PPD profile PPT
      cpuFreqCap = pkgs.writeShellScriptBin "cpu-freq-cap" ''
        set -euo pipefail

        ARMOURY="/sys/class/firmware-attributes/asus-armoury/attributes"
        GAMING_FLAG="/run/ppd-power-tuning-gaming"

        set_max_freq() {
          local khz="$1"
          for f in /sys/devices/system/cpu/cpu*/cpufreq/scaling_max_freq; do
            printf '%s\n' "$khz" > "$f"
          done
        }

        reset_max_freq() {
          for f in /sys/devices/system/cpu/cpu*/cpufreq/scaling_max_freq; do
            printf '%s\n' "$(< "''${f%scaling_max_freq}cpuinfo_max_freq")" > "$f"
          done
        }

        NVIDIA_SMI="/run/current-system/sw/bin/nvidia-smi"
        NVIDIA_PM="/sys/bus/pci/devices/0000:01:00.0/power/runtime_status"

        case "''${1:-}" in
          battery)
            ${pkgs.coreutils}/bin/rm -f "$GAMING_FLAG"
            if [[ -w "$ARMOURY/ppt_pl1_spl/current_value" ]]; then
              reset_max_freq
              ${ppdApplyPower} || true
            else
              set_max_freq 3000000
            fi
            ;;
          cap|gaming)
            : > "$GAMING_FLAG"
            set_max_freq 4200000
            ${ppdApplyPower} || true
            if [[ -x "$NVIDIA_SMI" ]]; then
              "$NVIDIA_SMI" -lgc 0,2400 >/dev/null 2>&1 || true
            fi
            ;;
          reset)
            ${pkgs.coreutils}/bin/rm -f "$GAMING_FLAG"
            reset_max_freq
            ${ppdApplyPower} || true
            # Only reset GPU clock cap if RTX 5060 is awake (avoid waking D3cold on battery)
            if [[ -x "$NVIDIA_SMI" && -r "$NVIDIA_PM" && "$(< "$NVIDIA_PM")" == "active" ]]; then
              "$NVIDIA_SMI" -rgc >/dev/null 2>&1 || true
            fi
            ;;
          *)
            echo "Usage: $0 {battery|cap|gaming|reset}" >&2
            exit 1
            ;;
        esac
      '';

      # Event-driven PPD profile watcher: delegates to `ppdApplyPower` on boot,
      # PPD ActiveProfile changes, AC/DC transitions, and resume from sleep.
      ppdPowerTuning = pkgs.writeShellScript "ppd-power-tuning" ''
        set -euo pipefail

        DBUS_MON="${pkgs.dbus}/bin/dbus-monitor"
        SLEEP="${pkgs.coreutils}/bin/sleep"

        # Wait briefly for power-profiles-daemon D-Bus readiness at boot
        for _ in 1 2 3 4 5 6 7 8 9 10; do
          if ${ppdApplyPower}; then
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
            ${ppdApplyPower} || true
          elif (( in_prepare_for_sleep == 1 )) && [[ "$line" == *"boolean true"* ]]; then
            in_prepare_for_sleep=0
          elif [[ "$line" == *'string "ActiveProfile"'* || "$line" == *'string "OnBattery"'* ]]; then
            "$SLEEP" 0.3
            ${ppdApplyPower} || true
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

      # Prevent AMD GPIO 16 (`AMDI0030:00`, IRQ 31 / `pinctrl_amd` IRQ 7) from
      # immediately waking `s2idle` when plugged into AC + external HDMI.
      boot.kernelParams = [ "gpiolib_acpi.ignore_wake=AMDI0030:00@16" ];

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
      systemd = {
        tmpfiles.rules = [
          "L+ /usr/local/bin/cpu-freq-cap - - - - ${cpuFreqCap}/bin/cpu-freq-cap"
        ];

        services = {
          # Windows Dynamic Lighting (HID LampArray) leaves the FA608 ITE51368 (0B05:19B6)
          # I2C-HID keyboard controller out of autonomous/EC mode across reboots, disabling
          # both asusctl and Fn backlight keys. Send feature report 0x46=1 (70,1) on boot.
          asus-kbd-autonomous-mode = {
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
          disable-spurious-acpi-wakeup = {
            description = "Disable spurious ACPI wakeup sources for reliable s2idle suspend";
            wantedBy = [ "multi-user.target" ];
            serviceConfig = {
              Type = "oneshot";
              RemainAfterExit = true;
              ExecStart = "${disableSpuriousWakeup}";
            };
          };

          # Watch power-profiles-daemon over D-Bus to apply per-profile CPU PPT + boost
          ppd-power-tuning = {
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

          # Allow keyd's f21 touchpad-toggle command to write `/sys/devices/.../inhibited`
          # without relaxing NoNewPrivileges / RestrictSUIDSGID hardening
          keyd.serviceConfig = {
            ProtectKernelTunables = lib.mkForce false;
            ReadWritePaths = [ "/sys/devices" ];
          };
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
