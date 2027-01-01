{
  flake.modules.nixos.host-tuf-a16 =
    { lib, pkgs, ... }:
    let
      # Mirrors dian.files/system/keyd/touchpad_toggle.sh (ASUS WMI Fn+F10 -> f21)
      touchpadToggle = pkgs.writeShellApplication {
        name = "touchpad-toggle";
        runtimeInputs = [
          pkgs.coreutils
          pkgs.findutils
          pkgs.gnugrep
          pkgs.util-linux
        ];
        text = ''
          TOUCHPAD_PATH=$(find /sys/devices -name "inhibited" -path "*input*" 2>/dev/null | while read -r f; do
            name_file="''${f%/*}/name"
            if [[ -f "$name_file" ]] && grep -qi touchpad "$name_file"; then
              echo "$f"
              break
            fi
          done | head -n 1)

          if [[ -z "$TOUCHPAD_PATH" ]] || [[ ! -f "$TOUCHPAD_PATH" ]]; then
            logger -t "keyd-touchpad" "Touchpad inhibited file not found"
            exit 1
          fi

          CURRENT=$(< "$TOUCHPAD_PATH")
          if [[ "$CURRENT" = "0" ]]; then
            echo 1 > "$TOUCHPAD_PATH"
            logger -t "keyd-touchpad" "Touchpad disabled"
          else
            echo 0 > "$TOUCHPAD_PATH"
            logger -t "keyd-touchpad" "Touchpad enabled"
          fi
        '';
      };
    in
    {
      # ============================================================================
      # ASUS-Specific Hotkeys (Fn+F10 Touchpad Toggle & Copilot Key Remap)
      # ============================================================================

      # Allow keyd's f21 touchpad-toggle command to write `/sys/devices/.../inhibited`
      # without relaxing NoNewPrivileges / RestrictSUIDSGID hardening
      systemd.services.keyd.serviceConfig = {
        ProtectKernelTunables = lib.mkForce false;
        ReadWritePaths = [ "/sys/devices" ];
      };

      # On FA608UMI, Fn+F10 also emits a synthetic LeftCtrl+LeftMeta+0x76 (F24) chord on
      # atkbd; absorb it in `lctrl_absorb` / `meta` so `leftcontrol = capslock` never fires.
      services.keyd.keyboards.default.settings = {
        main = {
          f21 = "command(${lib.getExe touchpadToggle})";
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
    };
}
