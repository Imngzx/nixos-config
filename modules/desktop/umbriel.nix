{ inputs, ... }:
{
  flake.modules.nixos.umbriel =
    { pkgs, ... }:
    let
      inherit (pkgs.stdenv.hostPlatform) system;
      pollenPkgs = inputs.pollen.packages.${system};
    in
    {
      # ============================================================================
      # Pollen Wayland Desktop Stack (uses NixOS unstable's built-in programs.umbriel):
      #   - Umbriel compositor + xdg-desktop-portal-umbriel
      #   - Pollen Desktop + Pollen Settings + Pollen Session (systemd user units)
      #   - Pollen Greeter (lock screen; greetd + noctalia-greeter handles login)
      #   - Luciole Wayland file manager / FileChooser
      # ============================================================================

      programs.umbriel = {
        enable = true;
        package = pollenPkgs.umbriel;
        portalPackage = pollenPkgs.xdg-desktop-portal-umbriel;
      };

      # Register the Pollen Wayland session and its systemd user services
      services.displayManager.sessionPackages = [ pollenPkgs.pollen-session ];
      systemd.packages = [ pollenPkgs.pollen-session ];

      # XDG Desktop Portals (Pollen session portals + Umbriel + Luciole FileChooser + GTK fallback)
      xdg.portal = {
        enable = true;
        xdgOpenUsePortal = true;
        configPackages = [ pollenPkgs.pollen-session ];
        extraPortals = [
          pollenPkgs.xdg-desktop-portal-umbriel
          pollenPkgs.pollen-desktop
          pollenPkgs.luciole
          pkgs.xdg-desktop-portal-gtk
        ];
        config = {
          common.default = [ "gtk" ];
          umbriel = {
            default = [
              "umbriel"
              "gtk"
            ];
            "org.freedesktop.impl.portal.FileChooser" = [
              "luciole"
              "gtk"
            ];
            "org.freedesktop.impl.portal.Settings" = [
              "gtk"
              "pollen"
            ];
          };
        };
      };

      # Set Luciole as the default file manager (`inode/directory`)
      xdg.mime = {
        enable = true;
        defaultApplications = {
          "inode/directory" = "dev.noctalia.luciole.desktop";
        };
      };

      # GVfs & udisks2 for Luciole trash, mounts, and removable drives
      services = {
        gvfs.enable = true;
        udisks2.enable = true;
        tumbler.enable = true;
      };

      # DDC/CI external monitor brightness support for Pollen (`enable_ddcutil = true`)
      hardware.i2c.enable = true;

      # D-Bus & Wayland helpers expected in a Wayland session
      programs.dconf.enable = true;

      # Native Wayland for all Chromium / Electron apps
      environment.sessionVariables = {
        NIXOS_OZONE_WL = "1";
      };

      environment.systemPackages = [
        pollenPkgs.pollen-session
        pollenPkgs.pollen-desktop
        pollenPkgs.pollen-settings
        pollenPkgs.pollen-greeter # Lock screen
        pollenPkgs.pollen-calc
        pollenPkgs.luciole
        pkgs.libnotify
        pkgs.brightnessctl
        pkgs.ddcutil
        pkgs.playerctl
        pkgs.wl-clipboard
        pkgs.cliphist
        pkgs.xdg-utils
      ];
    };
}
