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

        settings = {
          experimental-features = [
            "nix-command"
            "flakes"
          ];
          auto-optimise-store = true;
          warn-dirty = false;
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
            "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWp0xNFQsBRglJzxWPp3dkU4="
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

      environment.systemPackages = [
        pkgs.nvd
        pkgs.nix-output-monitor
        inputs.iets.packages.${pkgs.stdenv.hostPlatform.system}.default
      ];
    };
}
