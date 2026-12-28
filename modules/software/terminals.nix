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
  # Terminals (mirrors dian.files `terminals` group — EXCLUDING rex, herdr, herdr-app)
  # ============================================================================

  environment.systemPackages = [
    inputs.ghostty.packages.${system}.default # Bleeding-edge Ghostty flake
    pkgs.kitty
    pkgs.foot
    pkgs.tmux
  ];
}
