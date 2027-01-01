{ inputs, ... }:
{
  flake.modules.nixos.umbriel =
    { pkgs, ... }:
    let
      inherit (pkgs.stdenv.hostPlatform) system;
      umbrielPortal = inputs.xdg-desktop-portal-umbriel.packages.${system}.default;
      noctaliaPkg = inputs.noctalia.packages.${system}.default;
      luciolePkg = inputs.luciole.packages.${system}.default;
    in
    {
      imports = [
        inputs.umbriel.nixosModules.default
      ];

      # ============================================================================
      # DE-less Umbriel Wayland Stack:
      #   - Umbriel compositor (bleeding-edge cachix branch)
      #   - Noctalia v5 shell
      #   - Luciole Wayland file manager / FileChooser
      #   - xdg-desktop-portal-umbriel + GTK fallback
      # ============================================================================

      programs.umbriel = {
        enable = true;
        portalPackage = umbrielPortal;
      };

      # XDG Desktop Portals (Umbriel portal + Luciole FileChooser + GTK fallback)
      xdg.portal = {
        enable = true;
        xdgOpenUsePortal = true;
        extraPortals = [
          umbrielPortal
          luciolePkg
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

      # DDC/CI external monitor brightness support for Noctalia (`enable_ddcutil = true`)
      hardware.i2c.enable = true;

      # D-Bus & Wayland helpers expected in a DE-less session
      programs.dconf.enable = true;

      # Native Wayland for all Chromium / Electron apps
      environment.sessionVariables = {
        NIXOS_OZONE_WL = "1";
      };

      environment.systemPackages = [
        noctaliaPkg
        luciolePkg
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
