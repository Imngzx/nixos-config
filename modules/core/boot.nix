{
  inputs,
  lib,
  pkgs,
  ...
}:
{
  nixpkgs.overlays = [
    inputs.nix-cachyos-kernel.overlays.pinned
  ];

  # Default CachyOS kernel (individual hosts override with CPU-tier variant, e.g. zen4)
  boot.kernelPackages = lib.mkDefault pkgs.cachyosKernels.linuxPackages-cachyos-latest;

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
}
