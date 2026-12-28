{
  description = "Dendritic modular NixOS configuration for ASUS TUF Gaming A16 (FA608UM) — CachyOS kernel + Umbriel + Noctalia v5";

  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixos-unstable/nixexprs.tar.xz";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    import-tree.url = "github:denful/import-tree";

    # --- Chaotic-Nyx (CachyOS kernel + public binary cache) ---
    chaotic.url = "github:chaotic-cx/nyx/nyxpkgs-unstable";

    # --- Noctalia / Umbriel DE-less Wayland Stack (NO nixpkgs.follows for Cachix hits) ---
    umbriel.url = "github:noctalia-dev/umbriel/cachix";
    xdg-desktop-portal-umbriel.url = "github:noctalia-dev/xdg-desktop-portal-umbriel/cachix";
    noctalia.url = "github:noctalia-dev/noctalia/cachix";
    noctalia-greeter.url = "github:noctalia-dev/noctalia-greeter/cachix";
    luciole.url = "github:noctalia-dev/luciole/cachix";

    # --- Bleeding-Edge Apps (NO nixpkgs.follows where upstream Cachix is used) ---
    neovim-nightly-overlay.url = "github:nix-community/neovim-nightly-overlay";
    sonora.url = "github:sonorahq/sonora/nightly";
    helium = {
      url = "github:oxcl/nix-flake-helium-browser";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # --- Hybrid GPU Manager (eBPF + BPF LSM) ---
    cardwire = {
      url = "github:OpenGamingCollective/cardwire";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # --- Modern Nix Tooling ---
    iets = {
      url = "github:numtide/iets";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # --- NixOS-WSL ---
    nixos-wsl = {
      url = "github:nix-community/NixOS-WSL/main";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } (inputs.import-tree ./modules);
}
