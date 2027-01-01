{
  flake.modules.nixos.media =
    { pkgs, ... }:
    {
      # ============================================================================
      # Media Workstation (video editing, raster/photo editing, audio tagging/analysis)
      # ============================================================================

      environment.systemPackages = with pkgs; [
        kdePackages.kdenlive
        krita
        picard
        spek
      ];
    };
}
