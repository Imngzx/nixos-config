{
  flake.modules.nixos.host-tuf-a16 =
    { lib, pkgs, ... }:
    let
      # Single source of truth for ASUS CPU PPT limits & per-policy boost (serialized via flock).
      #   - Gaming active (`/run/ppd-power-tuning-gaming`): 40W PL1 / 50W peak, boost on
      #   - `power-saver`:  15W PL1 / 35W peak (firmware floor), boost off
      #   - `balanced`:     40W PL1 / 60W peak (PL2/PL3), boost on
      #   - `performance`:  60W PL1 / 75W sPPT / 80W fPPT, boost on (PPD sets EPP performance)
      ppdApplyPower = pkgs.writeShellApplication {
        name = "ppd-apply-power";
        runtimeInputs = [
          pkgs.power-profiles-daemon
          pkgs.util-linux
        ];
        text = ''
          ARMOURY="/sys/class/firmware-attributes/asus-armoury/attributes"
          GLOBAL_BOOST="/sys/devices/system/cpu/cpufreq/boost"
          GAMING_FLAG="/run/ppd-power-tuning-gaming"
          LOCK_FILE="/run/ppd-power-tuning.lock"

          exec 9>"$LOCK_FILE"
          flock 9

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
            local_mode=$(powerprofilesctl get 2>/dev/null || true)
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
      };

      # Root-owned helper for CPU frequency & gaming PPT coordination on FA608UM:
      #   - `battery`: clears gaming override and re-applies PPD PPT (falls back to 3.0 GHz cap if armoury unavailable)
      #   - `cap`/`gaming`: marks gaming active (40W PL1 / 50W peak via ppd-apply-power) + 4.2 GHz CPU cap + RTX 5060 clock cap
      #   - `reset`: clears gaming override, restores unlocked clocks, and re-applies active PPD profile PPT
      cpuFreqCap = pkgs.writeShellApplication {
        name = "cpu-freq-cap";
        runtimeInputs = [
          pkgs.coreutils
          ppdApplyPower
        ];
        text = ''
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
              rm -f "$GAMING_FLAG"
              if [[ -w "$ARMOURY/ppt_pl1_spl/current_value" ]]; then
                reset_max_freq
                ppd-apply-power || true
              else
                set_max_freq 3000000
              fi
              ;;
            cap|gaming)
              : > "$GAMING_FLAG"
              set_max_freq 4200000
              ppd-apply-power || true
              if [[ -x "$NVIDIA_SMI" ]]; then
                "$NVIDIA_SMI" -lgc 0,2400 >/dev/null 2>&1 || true
              fi
              ;;
            reset)
              rm -f "$GAMING_FLAG"
              reset_max_freq
              ppd-apply-power || true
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
      };

      # Event-driven PPD profile watcher: delegates to `ppd-apply-power` on boot,
      # PPD ActiveProfile changes, AC/DC transitions, and resume from sleep.
      ppdPowerTuning = pkgs.writeShellApplication {
        name = "ppd-power-tuning";
        runtimeInputs = [
          pkgs.coreutils
          pkgs.dbus
          ppdApplyPower
        ];
        text = ''
          # Wait briefly for power-profiles-daemon D-Bus readiness at boot
          for _ in 1 2 3 4 5 6 7 8 9 10; do
            if ppd-apply-power; then
              break
            fi
            sleep 0.5
          done

          # Single zero-polling D-Bus monitor for PPD profile changes, AC/DC plug/unplug, and sleep resume
          in_prepare_for_sleep=0
          dbus-monitor --system \
            "type='signal',interface='org.freedesktop.DBus.Properties',member='PropertiesChanged',path='/org/freedesktop/UPower/PowerProfiles'" \
            "type='signal',interface='org.freedesktop.DBus.Properties',member='PropertiesChanged',path='/org/freedesktop/UPower'" \
            "type='signal',interface='org.freedesktop.login1.Manager',member='PrepareForSleep'" | while IFS= read -r line; do
            if [[ "$line" == *"member=PrepareForSleep"* ]]; then
              in_prepare_for_sleep=1
            elif (( in_prepare_for_sleep == 1 )) && [[ "$line" == *"boolean false"* ]]; then
              in_prepare_for_sleep=0
              sleep 1
              ppd-apply-power || true
            elif (( in_prepare_for_sleep == 1 )) && [[ "$line" == *"boolean true"* ]]; then
              in_prepare_for_sleep=0
            elif [[ "$line" == *'string "ActiveProfile"'* || "$line" == *'string "OnBattery"'* ]]; then
              sleep 0.3
              ppd-apply-power || true
            fi
          done
        '';
      };
    in
    {
      # ============================================================================
      # Power Profiles Daemon, ASUS CPU PPT Tuning & GameMode Frequency Cap
      # ============================================================================

      services = {
        # Noctalia, Umbriel, and GameMode talk to PPD over D-Bus.
        power-profiles-daemon.enable = true;
        upower.enable = true;
      };

      environment.systemPackages = [ cpuFreqCap ];

      # Expose `/run/current-system/sw/bin/cpu-freq-cap` and symlink at `/usr/local/bin/cpu-freq-cap`
      # so existing `~/.config/gamemode.ini` works unchanged, with NOPASSWD sudoers rule.
      systemd = {
        tmpfiles.rules = [
          "L+ /usr/local/bin/cpu-freq-cap - - - - ${lib.getExe cpuFreqCap}"
        ];

        services.ppd-power-tuning = {
          description = "Apply ASUS CPU PPT wattage and boost per power-profiles-daemon profile";
          after = [ "dbus.service" ];
          wants = [ "dbus.service" ];
          wantedBy = [ "multi-user.target" ];
          serviceConfig = {
            Type = "simple";
            ExecStart = lib.getExe ppdPowerTuning;
            Restart = "on-failure";
            RestartSec = "3s";
            NoNewPrivileges = true;
            PrivateTmp = true;
            PrivateNetwork = true;
            ProtectHome = true;
          };
        };
      };

      # Wire 4.2 GHz CPU freq cap into Feral GameMode hooks for FA608UM
      programs.gamemode.settings.custom = {
        start = "/run/wrappers/bin/sudo /usr/local/bin/cpu-freq-cap cap";
        end = "/run/wrappers/bin/sudo /usr/local/bin/cpu-freq-cap reset";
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
                  command = "${lib.getExe cpuFreqCap} ${arg}";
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
