{ inputs, config, ... }:
let
  m = config.flake.modules.nixos;
  inherit (config.nixos) base;
in
{
  flake.nixosConfigurations.tuf-a16 = inputs.nixpkgs.lib.nixosSystem {
    modules = [
      m.host-tuf-a16
    ];
  };

  flake.modules.nixos.host-tuf-a16 =
    { pkgs, ... }:
    {
      imports = [
        # --- Shared Host-Agnostic Core Base ---
        base

        # --- DE-less Umbriel Wayland Desktop ---
        m.greeter
        m.umbriel
        m.input
        m.theming
        m.fonts

        # --- Software Stack (mirrors dian.files minus rex/herdr/herdr-app) ---
        m.terminals
        m.cli
        m.apps
        m.media
        m.gaming
        m.dev
      ];

      # --- Typed Host Identity (shared defaults & wiring live in core/_machine-options.nix) ---
      machine = {
        hostname = "tuf-a16";
        stateVersion = "26.11";
      };

      # --- CPU-Specific Overrides (Ryzen 7 260 / Zen 4) ---

      boot.kernelPackages = pkgs.linuxPackages_cachyos;
      hardware.cpu.amd.updateMicrocode = true;

      # Dual-boot with Windows: store local time in RTC
      time.hardwareClockInLocalTime = true;

      # Bluetooth (AX210 combo card; Noctalia handles Bluetooth UI — stay powered off until toggled)
      hardware.bluetooth = {
        enable = true;
        powerOnBoot = false;
      };
    };
}
