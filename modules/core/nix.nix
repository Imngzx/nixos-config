{
  inputs,
  pkgs,
  self,
  ...
}:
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

      # Binary caches (mirrors flake.nix nixConfig so `nh` / root builds always hit cache)
      substituters = [
        "https://cache.nixos.org"
        "https://nix-community.cachix.org"
        "https://noctalia.cachix.org"
        "https://sonora.cachix.org"
        "https://yazi.cachix.org"
        "https://cache.lantian.pub/lantian"
        "https://cache.xinux.uz"
      ];
      trusted-public-keys = [
        "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
        "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
        "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWp0xNFQsBRglJzxWPp3dkU4="
        "sonora.cachix.org-1:qbPeDsvZPbwUWHpQS5Oe0bjz5oHAVscHem+MCzwrc9Q="
        "yazi.cachix.org-1:Dcdz63NZKfvUCbDGngQDAZq6kOroIrFoyO064uvLh8k="
        "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ="
        "cache.xinux.uz:BXCrtqejFjWzWEB9YuGB7X2MV4ttBur1N8BkwQRdH+0="
      ];
    };
  };

  nixpkgs.config.allowUnfree = true;

  # --- Pin the exact flake source snapshot inside every generation (/run/current-system/src) ---
  system.systemBuilderCommands = ''
    ln -s ${self.sourceInfo.outPath} $out/src
  '';

  # --- Modern NixOS CLI Helper (`nh os switch`, `nh clean`) ---
  programs.nh = {
    enable = true;
    flake = "/home/alice/nixos-config"; # Adjust if you keep this repo elsewhere
    clean = {
      enable = true;
      extraArgs = "--keep-since 7d --keep 5";
    };
  };

  # --- Run unpatched Linux binaries (AppImages, bob, uv, bun, games) ---
  programs.nix-ld = {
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
  programs.nix-index-database.comma.enable = true;
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };

  environment.systemPackages = [
    pkgs.nvd
    pkgs.nix-output-monitor
    inputs.iets.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];
}
