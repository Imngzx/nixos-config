{ inputs, ... }:
{
  flake.modules.nixos.apps =
    { lib, pkgs, ... }:
    let
      inherit (pkgs.stdenv.hostPlatform) system;
      audioMimes = [
        "audio/aac"
        "audio/mp4"
        "audio/mpeg"
        "audio/ogg"
        "audio/vorbis"
        "audio/x-flac"
        "audio/x-mp3"
        "audio/x-oggflac"
        "audio/x-vorbis"
        "audio/x-vorbis+ogg"
        "audio/x-wav"
      ];
      imageMimes = [
        "image/avif"
        "image/bmp"
        "image/heif"
        "image/jpeg"
        "image/png"
        "image/webp"
        "image/x-icns"
      ];
      textMimes = [
        "application/javascript"
        "application/json"
        "application/toml"
        "application/x-shellscript"
        "application/x-yaml"
        "text/css"
        "text/csv"
        "text/javascript"
        "text/markdown"
        "text/plain"
        "text/rust"
        "text/x-c++hdr"
        "text/x-c++src"
        "text/x-chdr"
        "text/x-csrc"
        "text/x-diff"
        "text/x-go"
        "text/x-ini"
        "text/x-log"
        "text/x-lua"
        "text/x-makefile"
        "text/x-markdown"
        "text/x-nix"
        "text/x-patch"
        "text/x-python"
        "text/x-shellscript"
        "text/xml"
        "text/yaml"
      ];
      videoMimes = [
        "application/x-matroska"
        "video/3gp"
        "video/3gpp"
        "video/3gpp2"
        "video/avi"
        "video/divx"
        "video/dv"
        "video/fli"
        "video/flv"
        "video/mp2t"
        "video/mp4"
        "video/mp4v-es"
        "video/mpeg"
        "video/msvideo"
        "video/ogg"
        "video/quicktime"
        "video/vnd.divx"
        "video/vnd.mpegurl"
        "video/vnd.rn-realvideo"
        "video/webm"
        "video/x-avi"
        "video/x-flv"
        "video/x-m4v"
        "video/x-matroska"
        "video/x-mpeg2"
        "video/x-ms-asf"
        "video/x-ms-wmv"
        "video/x-ms-wmx"
        "video/x-msvideo"
        "video/x-ogm"
        "video/x-ogm+ogg"
        "video/x-theora"
        "video/x-theora+ogg"
      ];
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

      # System-wide default apps (mirrors dian.files/configs/mimeapps/mimeapps.list)
      xdg.mime.defaultApplications =
        {
          "application/pdf" = "okularApplication_pdf.desktop";
          "x-scheme-handler/mailto" = "helium.desktop";
        }
        // lib.genAttrs audioMimes (_: "sonora.desktop")
        // lib.genAttrs imageMimes (_: "org.kde.gwenview.desktop")
        // lib.genAttrs textMimes (_: "neovide.desktop")
        // lib.genAttrs videoMimes (_: "mpv.desktop");

      environment.systemPackages = [
        # Compatibility alias for dotfiles/keybinds expecting `helium-browser` (Arch/AUR name)
        (pkgs.writeShellScriptBin "helium-browser" ''
          exec helium "$@"
        '')

        # Bleeding-edge Sonora music client
        inputs.sonora.packages.${system}.default

        # Documents & editors
        pkgs.neovide
        pkgs.kdePackages.okular
        pkgs.libreoffice-qt

        # Media & streaming
        pkgs.kdePackages.gwenview
        pkgs.mpv
        pkgs.ffmpeg
        pkgs.obs-studio

        # Communication
        pkgs.telegram-desktop
        pkgs.discord

        # System utilities
        pkgs.qdiskinfo
      ];
    };
}
