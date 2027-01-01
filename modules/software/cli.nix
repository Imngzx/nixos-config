{ inputs, ... }:
{
  flake.modules.nixos.cli =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      # ============================================================================
      # CLI & Dotfile Stack (mirrors dian.files `cli` group + shared/packages.md)
      #   - Neovim Nightly (direct flake package for nix-community.cachix.org hits)
      #   - Yazi (nixos-unstable)
      #   - Dotter (to deploy ~/dian.files user configs)
      # ============================================================================

      programs.git = {
        enable = true;
        package = pkgs.gitFull; # Includes git-credential-libsecret for Codeberg + gnome-keyring
      };
      programs.starship.enable = true;

      # Compatibility symlinks so dian.files/configs/git/config works unmodified on NixOS
      # (`/usr/bin/gh` is provided automatically by envfs when enabled; fallback symlink for WSL)
      systemd.tmpfiles.rules =
        lib.optional (!config.services.envfs.enable) "L+ /usr/bin/gh - - - - ${pkgs.gh}/bin/gh"
        ++ [
          "L+ /usr/lib/git-core/git-credential-libsecret - - - - ${pkgs.gitFull}/bin/git-credential-libsecret"
        ];

      environment.systemPackages = with pkgs; [
        # Bleeding-edge editor & file manager
        inputs.neovim-nightly-overlay.packages.${pkgs.stdenv.hostPlatform.system}.default
        vim-startuptime
        yazi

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
        poppler-utils
        ffmpegthumbnailer
        imagemagick
        lz4
        zstd
        ntfs3g
        ps_mem
        nmap
      ];
    };
}
