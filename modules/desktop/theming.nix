{
  flake.modules.nixos.theming =
    { pkgs, ... }:
    {
      # ============================================================================
      # Qt5 / Qt6 Theming (Darkly + qt5ct/qt6ct) & Cursors (no KDE / Plasma)
      # ============================================================================

      qt = {
        enable = true;
        platformTheme = "qt5ct";
      };

      environment.sessionVariables = {
        QT_QPA_PLATFORMTHEME_QT6 = "qt6ct";
        QT_WAYLAND_DISABLE_WINDOWDECORATION = "1";
        XCURSOR_THEME = "Bibata-Modern-Ice";
        XCURSOR_SIZE = "24";
      };

      environment.systemPackages = with pkgs; [
        # Qt5 & Qt6 configuration tools + Darkly style (for Qt apps like OBS/Telegram/fcitx5)
        libsForQt5.qt5ct
        kdePackages.qt6ct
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
