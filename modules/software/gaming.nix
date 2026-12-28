{
  flake.modules.nixos.gaming =
    { pkgs, ... }:
    {
      # ============================================================================
      # Gaming Stack (Steam, Feral GameMode + 4.2 GHz CPU cap, MangoHud, ProtonPlus)
      # Matches machines/asus-tuf-a16/hardware/asus-and-power.md
      # ============================================================================

      programs = {
        steam = {
          enable = true;
          remotePlay.openFirewall = true;
          dedicatedServer.openFirewall = true;
          gamescopeSession.enable = true;
          extraCompatPackages = with pkgs; [
            proton-cachyos-bin_x86_64_v3
            proton-ge-bin
          ];
        };

        gamescope.enable = true;

        # GameMode elevates PPD to `performance` during gaming
        # (Host-specific CPU freq hooks live in modules/hosts/<host>/asus-and-power.nix)
        gamemode = {
          enable = true;
          enableRenice = true;
          settings = {
            general = {
              renice = 10;
              desiredgov = "performance";
            };
          };
        };
      };

      environment.systemPackages = with pkgs; [
        mangohud
        protonplus
      ];
    };
}
