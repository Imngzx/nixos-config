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
  # CLI & Dotfile Stack (mirrors dian.files `cli` group + shared/packages.md)
  #   - Neovim Nightly (neovim-nightly-overlay)
  #   - Yazi (official upstream flake + Cachix)
  #   - Dotter (to deploy ~/dian.files user configs)
  # ============================================================================

  nixpkgs.overlays = [
    inputs.neovim-nightly-overlay.overlays.default
  ];

  programs.git = {
    enable = true;
    package = pkgs.gitFull; # Includes git-credential-libsecret for Codeberg + gnome-keyring
  };
  programs.starship.enable = true;

  # Compatibility symlinks so dian.files/configs/git/config works unmodified on NixOS
  # (`/usr/bin/gh` and `/usr/lib/git-core/git-credential-libsecret`)
  systemd.tmpfiles.rules = [
    "L+ /usr/bin/gh - - - - ${pkgs.gh}/bin/gh"
    "L+ /usr/lib/git-core/git-credential-libsecret - - - - ${pkgs.gitFull}/bin/git-credential-libsecret"
  ];

  environment.systemPackages = with pkgs; [
    # Bleeding-edge editor & file manager
    neovim # Provided by neovim-nightly-overlay
    inputs.yazi.packages.${system}.default

    # Shell & navigation
    fish
    eza
    fzf
    zoxide
    fd
    ripgrep
    bat

    # Dotfile manager
    dotter

    # Git, system inspection, media/TUI helpers
    lazygit
    gh
    fastfetch
    btop
    ncdu
    tree
    tokei
    cava
    p7zip
    unzip
    curl
    wget
    jq
    inotify-tools
    lshw
    pciutils
    usbutils
    resvg
    lz4
    zstd
    ntfs3g
    ps_mem
  ];
}
