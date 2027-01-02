{
  config,
  inputs,
  self,
  ...
}:
{
  nixos.base.imports = [ config.flake.modules.nixos.core-nix ];

  flake.modules.nixos.core-nix =
    { config, pkgs, ... }:
    {
      imports = [
        inputs.nix-index-database.nixosModules.nix-index
      ];

      # --- Use Lix (modern, faster community Nix implementation) ---
      nix = {
        package = pkgs.lixPackageSets.stable.lix;
        channel.enable = false;
        registry.nixpkgs.flake = inputs.nixpkgs;

        settings = {
          flake-registry = "";
          nix-path = [ "nixpkgs=flake:nixpkgs" ];
          use-xdg-base-directories = true;
          experimental-features = [
            "nix-command"
            "flakes"
          ];
          auto-optimise-store = true;
          warn-dirty = false;
          # Cap concurrent local builds (e.g. Pollen C++23) to prevent OOM on 16 GiB RAM
          max-jobs = 2;
          cores = 8;
          trusted-users = [
            "root"
            "@wheel"
          ];

          # Binary caches (configured in nix.settings rather than flake.nix nixConfig;
          # chaotic-cx/nyx also appends https://nyx-cache.chaotic.cx via its NixOS module)
          extra-substituters = [
            "https://nix-community.cachix.org"
            "https://noctalia.cachix.org"
            "https://sonora.cachix.org"
          ];
          extra-trusted-public-keys = [
            "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
            "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
            "sonora.cachix.org-1:qbPeDsvZPbwUWHpQS5Oe0bjz5oHAVscHem+MCzwrc9Q="
          ];
        };
      };

      nixpkgs.config.allowUnfree = true;

      # --- Pin the exact flake source snapshot inside every generation (/run/current-system/src) ---
      system.systemBuilderCommands = ''
        ln -s ${self.sourceInfo.outPath} $out/src
      '';

      programs = {
        nano.enable = false;

        # --- Modern NixOS CLI Helper (`nh os switch`, `nh clean`) ---
        nh = {
          enable = true;
          flake = config.machine.flakePath;
          clean = {
            enable = true;
            extraArgs = "--keep-since 7d --keep 5";
          };
        };

        # --- Run unpatched Linux binaries (AppImages, bob, uv, bun, games) ---
        nix-ld = {
          enable = true;
          libraries = with pkgs; [
            stdenv.cc.cc
            zlib
            zstd
            openssl
            curl
            glib
            libsecret
            libxcrypt-legacy
            libx11
            libxcursor
            libxi
            libxrandr
            libGL
            vulkan-loader
            wayland
            libxkbcommon
          ];
        };

        # --- Fast package lookup (`comma` -> `, <cmd>`) & direnv ---
        nix-index-database.comma.enable = true;
        direnv = {
          enable = true;
          nix-direnv.enable = true;
        };
      };

      # Drop unused local HTML / NixOS manual / dev docs
      documentation = {
        doc.enable = false;
        nixos.enable = false;
        dev.enable = false;
      };

      environment.systemPackages = [
        pkgs.nvd
        pkgs.nix-output-monitor
        pkgs.iets
      ];
    };
}
