{
  description = "Modular NixOS configuration for ASUS TUF Gaming A16 (FA608UM) — CachyOS Zen4 kernel + Umbriel + Noctalia v5";

  nixConfig = {
    extra-substituters = [
      "https://cache.nixos.org"
      "https://nix-community.cachix.org"
      "https://noctalia.cachix.org"
      "https://sonora.cachix.org"
      "https://yazi.cachix.org"
      "https://cache.lantian.pub/lantian"
      "https://cache.xinux.uz"
    ];
    extra-trusted-public-keys = [
      "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWp0xNFQsBRglJzxWPp3dkU4="
      "sonora.cachix.org-1:qbPeDsvZPbwUWHpQS5Oe0bjz5oHAVscHem+MCzwrc9Q="
      "yazi.cachix.org-1:Dcdz63NZKfvUCbDGngQDAZq6kOroIrFoyO064uvLh8k="
      "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ="
      "cache.xinux.uz:BXCrtqejFjWzWEB9YuGB7X2MV4ttBur1N8BkwQRdH+0="
    ];
  };

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";

    # --- CachyOS Zen4 Kernel (DO NOT add nixpkgs.follows or binary cache misses!) ---
    nix-cachyos-kernel.url = "github:xddxdd/nix-cachyos-kernel/release";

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
    ghostty.url = "github:ghostty-org/ghostty";
    sonora.url = "github:sonorahq/sonora/nightly";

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
