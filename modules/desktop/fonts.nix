{
  flake.modules.nixos.fonts =
    { pkgs, ... }:
    let
      apple-pingfang-fonts = pkgs.stdenvNoCC.mkDerivation {
        pname = "apple-pingfang-fonts";
        version = "0-unstable-2026-12-30";

        src = pkgs.fetchFromGitHub {
          owner = "witt-bit";
          repo = "applePingFangFonts";
          rev = "d1dca198a36197960e919f5ff60a215773c958e9";
          hash = "sha256-CY79vhHXvTv3Io3mvrTHGq31ukhxZm5IcJsEzRiSQVk=";
        };

        dontConfigure = true;
        dontBuild = true;

        installPhase = ''
          runHook preInstall
          mkdir -p $out/share/fonts/opentype/pingfang $out/share/fonts/truetype/pingfang
          find pingFang pingFangRelaxed pingFangUI -type f -name '*.otf' -exec cp -t $out/share/fonts/opentype/pingfang {} +
          find pingFang pingFangRelaxed pingFangUI -type f -name '*.ttf' -exec cp -t $out/share/fonts/truetype/pingfang {} +
          runHook postInstall
        '';
      };
    in
    {
      # ============================================================================
      # Fonts (mirrors dian.files/scripts/install-fonts.sh)
      #   - Apple PingFang (pingFang, pingFangRelaxed, pingFangUI)
      #   - Maple Mono NF CN (unhinted) — directly from nixpkgs
      #   - Noto CJK / Emoji / Nerd Font Symbols fallbacks
      # ============================================================================

      fonts = {
        enableDefaultPackages = true;
        fontDir.enable = true;

        packages = with pkgs; [
          apple-pingfang-fonts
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
