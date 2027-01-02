{
  description = "Dendritic modular NixOS configuration for ASUS TUF Gaming A16 (FA608UM) — CachyOS kernel + Pollen (Umbriel + Pollen Desktop + Luciole)";

  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixos-unstable/nixexprs.tar.xz";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    import-tree.url = "github:denful/import-tree";

    # --- Chaotic-Nyx (CachyOS kernel + public binary cache) ---
    chaotic.url = "github:chaotic-cx/nyx/nyxpkgs-unstable";

    # --- Pollen Wayland Desktop (Umbriel + Portal + Desktop + Settings + Lock Screen + Calc + Luciole) ---
    pollen = {
      url = "github:noctalia-dev/pollen";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # --- Login Greeter (kept on Cachix while pollen-login handoff SIGABRT is fixed upstream; NO nixpkgs.follows) ---
    noctalia-greeter.url = "github:noctalia-dev/noctalia-greeter/cachix";

    # --- Bleeding-Edge Apps (NO nixpkgs.follows where upstream Cachix is used) ---
    neovim-nightly-overlay.url = "github:nix-community/neovim-nightly-overlay";
    sonora.url = "github:sonorahq/sonora/nightly";
    helium = {
      url = "github:oxcl/nix-flake-helium-browser";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # --- Modern Nix Tooling ---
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

  outputs = inputs: inputs.flake-parts.lib.mkFlake { inherit inputs; } (inputs.import-tree ./modules);
}
