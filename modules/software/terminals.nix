{
  pkgs,
  ...
}:
{
  # ============================================================================
  # Terminals (mirrors dian.files `terminals` group — EXCLUDING rex, herdr, herdr-app)
  #   - ghostty_git from Chaotic-Nyx (pre-built & cached on nyx-cache.chaotic.cx)
  # ============================================================================

  environment.systemPackages = with pkgs; [
    ghostty_git
    kitty
    foot
    tmux
  ];
}
