{
  flake.modules.nixos.terminals =
    { pkgs, ... }:
    {
      # ============================================================================
      # Terminals (mirrors dian.files `terminals` group — EXCLUDING rex, herdr, herdr-app)
      #   - ghostty from nixos-unstable
      # ============================================================================

      environment.systemPackages = with pkgs; [
        ghostty
        kitty
        foot
        tmux
      ];
    };
}
