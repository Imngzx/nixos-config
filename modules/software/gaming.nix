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
            dwproton-bin
          ];
        };

        gamescope.enable = true;

        # GameMode elevates PPD to `performance` over D-Bus during gaming
        # (omit `desiredgov` so it never fights PPD / `amd-pstate-epp` active mode;
        # host-specific CPU freq hooks live in modules/hosts/<host>/asus-and-power.nix)
        gamemode = {
          enable = true;
          enableRenice = true;
          settings = {
            general = {
              renice = 10;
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
