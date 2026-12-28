{ inputs, ... }:
{
  nixos.base =
    { lib, pkgs, ... }:
    {
      imports = [
        inputs.chaotic.nixosModules.default
      ];

      # Default CachyOS kernel from Chaotic-Nyx (auto-configures Chaotic binary cache)
      boot.kernelPackages = lib.mkDefault pkgs.linuxPackages_cachyos;

      # --- Bootloader: systemd-boot, no Plymouth (clean verbose raw terminal boot) ---
      boot.loader = {
        systemd-boot = {
          enable = true;
          configurationLimit = 15;
          editor = false;
        };
        efi.canTouchEfiVariables = true;
        timeout = 2;
      };

      # Fast zstd initrd decompression on NVMe + Zen 4
      boot.initrd.compressor = "zstd";
      boot.initrd.compressorArgs = [ "-3" ];

      boot.plymouth.enable = false;

      # --- Kernel Parameters ---
      # - `nowatchdog`: CachyOS / fast boot & lower latency
      # - `lsm=...,bpf` is added automatically by `services.cardwired.enable = true`
      # - No `quiet` / `splash` for verbose boot output (per shared/remove-plymouth.md)
      boot.kernelParams = [
        "nowatchdog"
      ];

      # --- Virtual Console (per shared/systemd-and-console.md) ---
      console = {
        keyMap = "us";
        earlySetup = true;
      };
    };
}
