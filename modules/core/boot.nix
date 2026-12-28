{
  inputs,
  pkgs,
  ...
}:
{
  nixpkgs.overlays = [
    inputs.nix-cachyos-kernel.overlays.pinned
  ];

  # --- CachyOS Latest Zen4 Kernel (includes mainline 6.19+ asus-armoury & BORE/sched_ext) ---
  # Note: First bootstrap with default kernel if you haven't trusted cache.xinux.uz yet,
  # or pass `--accept-flake-config` on first switch to avoid local kernel compilation.
  boot.kernelPackages = pkgs.cachyosKernels.linuxPackages-cachyos-latest-zen4;

  # --- Bootloader: systemd-boot, no Plymouth (clean verbose raw terminal boot) ---
  boot.loader = {
    systemd-boot = {
      enable = true;
      configurationLimit = 15;
      editor = false;
    };
    efi.canTouchEfiVariables = true;
    timeout = 3;
  };

  boot.plymouth.enable = false;

  # --- Kernel Parameters ---
  # - `nowatchdog`: CachyOS / fast boot & lower latency
  # - `lsm=...,bpf`: REQUIRED for Cardwire eBPF LSM hybrid GPU management
  # - No `quiet` / `splash` for verbose boot output (per shared/remove-plymouth.md)
  boot.kernelParams = [
    "nowatchdog"
    "lsm=landlock,lockdown,yama,integrity,apparmor,bpf"
  ];

  # --- Microcode (systemd initrd is default in modern NixOS) ---
  hardware.cpu.amd.updateMicrocode = true;

  # --- Virtual Console (per shared/systemd-and-console.md) ---
  console = {
    keyMap = "us";
    earlySetup = true;
  };
}
