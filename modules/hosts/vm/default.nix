{ inputs, config, ... }:
let
  m = config.flake.modules.nixos;
  inherit (config.nixos) base;
in
{
  flake.nixosConfigurations.vm = inputs.nixpkgs.lib.nixosSystem {
    modules = [
      m.host-vm
    ];
  };

  flake.modules.nixos.host-vm =
    {
      config,
      lib,
      modulesPath,
      pkgs,
      ...
    }:
    {
      imports = [
        (modulesPath + "/profiles/qemu-guest.nix")

        # --- Shared Host-Agnostic Core Base ---
        base

        # --- DE-less Umbriel Wayland Desktop ---
        m.greeter
        m.umbriel
        m.input
        m.theming
        m.fonts

        # --- Software Stack (omit gaming to keep VM closure lean) ---
        m.terminals
        m.cli
        m.apps
        m.dev
      ];

      # --- Typed Host Identity ---
      machine = {
        username = "alice";
        userDescription = "Alice";
        hostname = "nixos-vm";
        system = "x86_64-linux";
        stateVersion = "26.11";
        timeZone = "Asia/Kuala_Lumpur";
        locale = "en_US.UTF-8";
        flakePath = "/home/alice/nixos-config";
      };

      nixpkgs.hostPlatform = config.machine.system;
      networking.hostName = config.machine.hostname;
      system.stateVersion = config.machine.stateVersion;

      # --- VM Kernel & Graphics (VirtIO GPU + VirGL, standard kernel for fast VM builds) ---
      boot.kernelPackages = lib.mkForce pkgs.linuxPackages;
      zramSwap.enable = lib.mkForce false;

      hardware.graphics = {
        enable = true;
        enable32Bit = true;
      };

      services = {
        scx-loader.enable = lib.mkForce false;
        qemuGuest.enable = true;
        spice-vdagentd.enable = true;
      };

      environment.sessionVariables = {
        WLR_NO_HARDWARE_CURSORS = "1";
      };

      # Initial login password for VM testing (noctalia-greeter / TTY / sudo)
      users.users.${config.machine.username}.initialPassword = "nixos";

      # Fallback root filesystem for `nix flake check` (overridden automatically by `build-vm`)
      fileSystems."/" = lib.mkDefault {
        device = "/dev/vda1";
        fsType = "ext4";
      };

      # --- Ephemeral QEMU VM settings (`nix build .#nixosConfigurations.vm.config.system.build.vm`) ---
      virtualisation.vmVariant = {
        virtualisation = {
          memorySize = 4096;
          cores = 4;
          diskSize = 8192;
          graphics = true;
          qemu.options = [
            "-device virtio-vga-gl"
            "-display gtk,gl=on"
          ];
        };
      };
    };
}
