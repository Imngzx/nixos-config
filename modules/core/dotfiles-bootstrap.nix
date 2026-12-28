{
  pkgs,
  ...
}:
{
  # ============================================================================
  # One-time Dotfiles Bootstrap (`~/dian.files`)
  # Runs automatically on first online boot ONLY when `/home/alice/dian.files`
  # does not exist yet. Never blocks offline rebuilds.
  # ============================================================================

  systemd.services.bootstrap-dianfiles = {
    description = "Clone ~/dian.files and initialize Dotter on first online boot";
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];

    unitConfig = {
      ConditionPathExists = "!/home/alice/dian.files";
    };

    path = [
      pkgs.gitFull
      pkgs.dotter
      pkgs.coreutils
    ];

    environment = {
      HOME = "/home/alice";
    };

    serviceConfig = {
      Type = "oneshot";
      User = "alice";
      Group = "users";
      WorkingDirectory = "/home/alice";
      Restart = "on-failure";
      RestartSec = "30s";
    };

    script = ''
      set -euo pipefail

      TARGET="/home/alice/dian.files"
      if [ -d "$TARGET" ]; then
        exit 0
      fi

      git clone https://github.com/Imngzx/dian.files.git "$TARGET"
      cd "$TARGET"

      # Configure dual GitHub + Codeberg push/fetch remotes (per dian.files/README.md)
      git remote set-url --add --push origin https://github.com/Imngzx/dian.files.git
      git remote set-url --add --push origin https://codeberg.org/JellyCat/dian.files.git
      git remote add codeberg https://codeberg.org/JellyCat/dian.files.git

      # Generate machine-local Dotter selection (excludes rex, herdr, herdr-app, dolphin)
      if [ ! -f "$TARGET/.dotter/local.toml" ]; then
        cat > "$TARGET/.dotter/local.toml" <<'EOF'
      packages = [
        # terminals (no rex)
        "foot",
        "ghostty",
        "kitty",
        "tmux",

        # cli
        "cli",

        # desktop (no dolphin, herdr, herdr-app)
        "fcitx5",
        "fcitx5-themes",
        "kdeglobals",
        "luciole",
        "mangohud",
        "noctalia",
        "opentabletdriver",
        "sonora",
        "umbriel",

        # qt
        "qt",
      ]

      [files]

      [variables]
      EOF
      fi

      # Deploy symlinks safely (never passes --force)
      dotter deploy || true
    '';
  };
}
