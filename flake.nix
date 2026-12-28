{
  description = "Modular NixOS configuration for ASUS TUF Gaming A16 (FA608UM) — CachyOS kernel + Umbriel + Noctalia v5";

  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixos-unstable/nixexprs.tar.xz";
    flake-parts.url = "github:hercules-ci/flake-parts";

    # --- Chaotic-Nyx (CachyOS kernel + public binary cache) ---
    chaotic.url = "github:chaotic-cx/nyx/nyxpkgs-unstable";

    # --- Noctalia / Umbriel DE-less Wayland Stack (NO nixpkgs.follows for Cachix hits) ---
    umbriel.url = "github:noctalia-dev/umbriel/cachix";
    xdg-desktop-portal-umbriel.url = "github:noctalia-dev/xdg-desktop-portal-umbriel";
    noctalia.url = "github:noctalia-dev/noctalia";
    noctalia-greeter.url = "github:noctalia-dev/noctalia-greeter";
    luciole.url = "github:noctalia-dev/luciole/cachix";

    # --- Bleeding-Edge Apps (NO nixpkgs.follows where upstream Cachix is used) ---
    neovim-nightly-overlay = {
      url = "github:nix-community/neovim-nightly-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    yazi.url = "github:sxyazi/yazi";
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
  };

  outputs = inputs @ {
    self,
    flake-parts,
    nixpkgs,
    ...
  }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [ "x86_64-linux" ];

      flake = {
        nixosConfigurations.tuf-a16 = nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          specialArgs = { inherit inputs self; };
          modules = [
            ./hosts/tuf-a16
          ];
        };
      };

      perSystem = { pkgs, ... }: {
        formatter = pkgs.nixfmt;
      };
    };
}
