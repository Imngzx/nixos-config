{
  flake.modules.nixos.theming =
    { lib, pkgs, ... }:
    {
      # ============================================================================
      # Qt5 / Qt6 Wayland Support, Widget Styles, Icons & Cursors
      # (Pollen manages Qt color schemes via QT_QPA_PLATFORMTHEME=kde / Settings portal)
      # ============================================================================

      environment.sessionVariables = {
        QT_WAYLAND_DISABLE_WINDOWDECORATION = "1";
        XCURSOR_THEME = "Bibata-Modern-Classic";
        XCURSOR_SIZE = "24";
      };

      # Default dconf cursor settings for GTK3/GTK4 apps (e.g. LibreOffice)
      programs.dconf.profiles.user.databases = [
        {
          settings."org/gnome/desktop/interface" = {
            cursor-theme = "Bibata-Modern-Classic";
            cursor-size = lib.gvariant.mkInt32 24;
          };
        }
      ];

      environment.systemPackages = with pkgs; [
        # Qt widget style & Wayland/SVG support (for Qt apps like OBS/Telegram/fcitx5)
        darkly
        kdePackages.qtsvg
        kdePackages.qtwayland
        libsForQt5.qtwayland

        # Icon & cursor themes
        kdePackages.breeze-icons
        adwaita-icon-theme
        bibata-cursors
      ];
    };
}
