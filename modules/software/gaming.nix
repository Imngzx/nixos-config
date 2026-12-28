{
  pkgs,
  ...
}:
{
  # ============================================================================
  # Gaming Stack (Steam, Feral GameMode + 4.2 GHz CPU cap, MangoHud, ProtonPlus)
  # Matches machines/asus-tuf-a16/hardware/asus-and-power.md
  # ============================================================================

  programs.steam = {
    enable = true;
    remotePlay.openFirewall = true;
    dedicatedServer.openFirewall = true;
    gamescopeSession.enable = true;
    extraCompatPackages = with pkgs; [
      proton-ge-bin
    ];
  };

  programs.gamescope.enable = true;

  # GameMode elevates PPD to `performance` and caps CPU freq to 4.2 GHz
  # via the root helper defined in hosts/tuf-a16/asus-and-power.nix
  programs.gamemode = {
    enable = true;
    enableRenice = true;
    settings = {
      general = {
        renice = 10;
        desiredgov = "performance";
      };
      custom = {
        start = "/run/wrappers/bin/sudo /usr/local/bin/cpu-freq-cap cap";
        end = "/run/wrappers/bin/sudo /usr/local/bin/cpu-freq-cap reset";
      };
    };
  };

  environment.systemPackages = with pkgs; [
    mangohud
    protonplus
  ];
}
