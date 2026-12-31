{
  flake.modules.nixos.input =
    { pkgs, ... }:
    {
      # ============================================================================
      # Input: keyd (exact dian.files layout), fcitx5 (CN + JP), OpenTabletDriver
      # ============================================================================

      # --- 1. keyd (host-specific hotkeys like ASUS f21 / Copilot live in hosts/<host>/) ---
      services.keyd = {
        enable = true;
        keyboards.default = {
          ids = [
            "*"
            # Exclude non-keyboard USB audio HID devices — keyd 2.6.0 hangs at 100% CPU
            # in device_grab() on 352f:010e (USB Condenser Microphone), locking grabbed keyboards.
            "-352f:010e"
            "-3302:3365"
          ];
          settings = {
            main = {
              leftalt = "layer(nav)";
              capslock = "layer(control)";
              leftcontrol = "capslock";
              backspace = "backslash";
              backslash = "backspace";
            };
            "nav:A" = {
              h = "left";
              j = "down";
              k = "up";
              l = "right";
            };
          };
        };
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
