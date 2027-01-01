{
  flake.modules.nixos.dev =
    { lib, pkgs, ... }:
    {
      # ============================================================================
      # Development Toolchains (mirrors shared/packages.md + zvm + Nix LSP/linters)
      # ============================================================================

      environment.systemPackages = with pkgs; [
        # Zig Version Manager (requested)
        zvm

        # Native C/C++/Build toolchains
        # Give clang lower priority (15 vs gcc's 10) to avoid `bin/cc` & `bin/c++` buildEnv collisions
        gcc
        (lib.setPrio 15 clang)
        clang-tools
        gnumake
        cmake
        ninja
        meson
        pkg-config
        just
        gperf
        ccache
        llvm
        lldb

        # Languages & runtimes
        go
        rustup
        lua-language-server
        tree-sitter
        python3
        nodejs
        yarn
        bun
        uv

        # Docs / Typesetting
        tectonic
        pandoc

        # Nix development & formatting
        nixd
        nixfmt
        statix
        deadnix
      ];
    };
}
