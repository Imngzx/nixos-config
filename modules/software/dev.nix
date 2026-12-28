{
  pkgs,
  ...
}:
{
  # ============================================================================
  # Development Toolchains (mirrors shared/packages.md + zvm + Nix LSP/linters)
  # ============================================================================

  environment.systemPackages = with pkgs; [
    # Zig Version Manager (requested)
    zvm

    # Native C/C++/Build toolchains
    gcc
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
    nodejs
    yarn
    bun
    uv

    # Docs / Typesetting
    tectonic

    # Nix development & formatting
    nixd
    nixfmt
    statix
    deadnix
  ];
}
