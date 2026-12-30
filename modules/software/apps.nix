{ inputs, ... }:
{
  flake.modules.nixos.apps =
    { pkgs, ... }:
    let
      inherit (pkgs.stdenv.hostPlatform) system;
    in
    {
      imports = [
        inputs.helium.nixosModules.default
      ];

      # ============================================================================
      # Desktop Applications (DE-less, no KDE — Luciole is the main file manager)
      #   - Sonora Nightly (official upstream flake + sonora.cachix.org)
      #   - Helium Browser (Wayland native, replaces Firefox)
      #   - Okular, mpv, ffmpeg, OBS Studio, Telegram
      # ============================================================================

      programs.helium = {
        enable = true;
        flags = [
          "--ozone-platform-hint=auto"
        ];
      };

      environment.systemPackages = [
        # Compatibility alias for dotfiles/keybinds expecting `helium-browser` (Arch/AUR name)
        (pkgs.writeShellScriptBin "helium-browser" ''
          exec helium "$@"
        '')

        # Bleeding-edge Sonora music client
        inputs.sonora.packages.${system}.default

        # Documents
        pkgs.kdePackages.okular

        # Media & streaming
        pkgs.mpv
        pkgs.ffmpeg-full
        pkgs.obs-studio

        # Communication
        pkgs.telegram-desktop
        pkgs.discord
      ];
    };
}
