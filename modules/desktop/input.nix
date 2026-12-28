{
  flake.modules.nixos.input =
    { lib, pkgs, ... }:
    let
      # Mirrors dian.files/system/keyd/touchpad_toggle.sh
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
    in
    {
      # ============================================================================
      # Input: keyd (exact dian.files layout), fcitx5 (CN + JP), OpenTabletDriver
      # ============================================================================

      # --- 1. keyd ---
      services.keyd = {
        enable = true;
        keyboards.default = {
          ids = [ "*" ];
          settings = {
            main = {
              leftalt = "layer(nav)";
              capslock = "layer(control)";
              leftcontrol = "capslock";
              backspace = "backslash";
              backslash = "backspace";
              # Touchpad toggle via Fn+F10 (f21 on ASUS WMI hotkeys)
              f21 = "command(${touchpadToggle})";
            };
            "nav:A" = {
              h = "left";
              j = "down";
              k = "up";
              l = "right";
            };
            # Remap TUF A16 Copilot key (Super+Shift+F23) to Right Meta
            "meta+shift" = {
              f23 = "rightmeta";
            };
          };
        };
      };

      # Allow keyd's f21 touchpad-toggle command to write `/sys/devices/.../inhibited`
      # without relaxing NoNewPrivileges / RestrictSUIDSGID hardening
      systemd.services.keyd.serviceConfig = {
        ProtectKernelTunables = lib.mkForce false;
        ReadWritePaths = [ "/sys/devices" ];
      };

      # --- 2. fcitx5 (Chinese Addons + Rime + Mozc) ---
      i18n.inputMethod = {
        enable = true;
        type = "fcitx5";
        fcitx5 = {
          waylandFrontend = true;
          addons = with pkgs; [
            qt6Packages.fcitx5-chinese-addons
            fcitx5-rime
            fcitx5-mozc
            fcitx5-gtk
            qt6Packages.fcitx5-qt
            kdePackages.fcitx5-configtool
          ];
        };
      };

      # --- 3. OpenTabletDriver (mirrors dian.files/configs/opentabletdriver) ---
      hardware.opentabletdriver = {
        enable = true;
        daemon.enable = true;
      };
    };
}
