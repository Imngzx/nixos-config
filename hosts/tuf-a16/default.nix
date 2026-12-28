{
  pkgs,
  ...
}:
{
  imports = [
    # --- Machine Hardware ---
    ./hardware-configuration.nix
    ./gpu.nix
    ./asus-and-power.nix
    ./wifi.nix

    # --- Core System ---
    ../../modules/core/nix.nix
    ../../modules/core/boot.nix
    ../../modules/core/cachyos-optimizations.nix
    ../../modules/core/networking.nix
    ../../modules/core/security.nix
    ../../modules/core/audio.nix
    ../../modules/core/users.nix
    ../../modules/core/dotfiles-bootstrap.nix

    # --- DE-less Umbriel Wayland Desktop ---
    ../../modules/desktop/greeter.nix
    ../../modules/desktop/umbriel.nix
    ../../modules/desktop/input.nix
    ../../modules/desktop/theming.nix
    ../../modules/desktop/fonts.nix

    # --- Software Stack (mirrors dian.files minus rex/herdr/herdr-app) ---
    ../../modules/software/terminals.nix
    ../../modules/software/cli.nix
    ../../modules/software/apps.nix
    ../../modules/software/gaming.nix
    ../../modules/software/dev.nix
  ];

  # --- Host Identity & CPU-Specific Overrides (Ryzen 7 260 / Zen 4) ---
  networking.hostName = "tuf-a16";
  boot.kernelPackages = pkgs.cachyosKernels.linuxPackages-cachyos-latest-zen4;
  hardware.cpu.amd.updateMicrocode = true;

  # Bluetooth (AX210 combo card)
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
  };
  services.blueman.enable = true;

  # Never change this after initial install (matches NixOS 26.11 "Zokor" for fresh install)
  system.stateVersion = "26.11";
}
