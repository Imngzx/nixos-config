{
  inputs,
  pkgs,
  ...
}:
let
  system = pkgs.stdenv.hostPlatform.system;
in
{
  # ============================================================================
  # Desktop Applications (DE-less, no KDE — Luciole is the main file manager)
  #   - Sonora Nightly (official upstream flake + sonora.cachix.org)
  #   - mpv, ffmpeg, OBS Studio, Telegram, Firefox
  # ============================================================================

  environment.systemPackages = [
    # Bleeding-edge Sonora music client
    inputs.sonora.packages.${system}.default

    # Documents
    pkgs.kdePackages.okular

    # Media & streaming
    pkgs.mpv
    pkgs.ffmpeg-full
    pkgs.obs-studio

    # Communication & browser
    pkgs.telegram-desktop
    pkgs.firefox
  ];
}
