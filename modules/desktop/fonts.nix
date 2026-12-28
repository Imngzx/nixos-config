{
  flake.modules.nixos.fonts =
    { pkgs, ... }:
    {
      # ============================================================================
      # Fonts (mirrors dian.files/scripts/install-fonts.sh)
      #   - Maple Mono NF CN (unhinted) — directly from nixpkgs
      #   - Noto CJK / Emoji / Inter fallbacks
      #   - Google Sans Flex & PingFang can still be installed to ~/.local/share/fonts
      #     via `~/dian.files/scripts/install-fonts.sh` (or wrapped in a local drv).
      # ============================================================================

      fonts = {
        enableDefaultPackages = true;
        fontDir.enable = true;

        packages = with pkgs; [
          maple-mono.NF-CN-unhinted
          maple-mono.truetype
          noto-fonts
          noto-fonts-cjk-sans
          noto-fonts-cjk-serif
          noto-fonts-color-emoji
          nerd-fonts.symbols-only
        ];

        fontconfig = {
          enable = true;
          defaultFonts = {
            monospace = [ "Maple Mono NF CN" ];
            sansSerif = [
              "PingFang HK"
              "Noto Sans CJK SC"
              "Noto Sans"
            ];
            serif = [
              "Noto Serif CJK SC"
              "Noto Serif"
            ];
            emoji = [ "Noto Color Emoji" ];
          };
        };
      };
    };
}
