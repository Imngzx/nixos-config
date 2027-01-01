{
  flake.modules.nixos.host-tuf-a16 =
    { config, pkgs, ... }:
    {
      # ============================================================================
      # Hybrid Graphics: AMD Radeon 780M (iGPU, primary) + NVIDIA RTX 5060 (Blackwell)
      # ============================================================================

      # Load amdgpu + nvidia; keep AMD as primary compositor/VA-API GPU so RTX 5060
      # can sleep in D3cold on battery.
      boot.kernelParams = [ "pci=realloc=on" ];

      # Dedicated Btrfs NOCOW (`+C`) directory for NVIDIA VRAM suspend dumps
      # (avoids zstd compression + CoW write amplification on s2idle sleep/wake),
      # and prevent systemd from freezing Wayland compositor (`umbriel`) before
      # `nvidia-drm` finishes tearing down display heads on suspend
      # (fixes `Flip event timeout on head 0/1`).
      systemd = {
        tmpfiles.rules = [
          "d /var/tmp/nvidia-vram 1777 root root -"
          "h /var/tmp/nvidia-vram - - - - +C"
        ];

        services = {
          systemd-suspend.serviceConfig.Environment = [
            "SYSTEMD_SLEEP_FREEZE_USER_SESSIONS=false"
          ];
          systemd-suspend-then-hibernate.serviceConfig.Environment = [
            "SYSTEMD_SLEEP_FREEZE_USER_SESSIONS=false"
          ];
        };
      };

      # S0ix (`s2idle`) power management for NVIDIA Open 620.x on FA608UM + VRAM dump path
      boot.extraModprobeConfig = ''
        options nvidia NVreg_EnableS0ixPowerManagement=1 NVreg_TemporaryFilePath=/var/tmp/nvidia-vram
      '';

      services.xserver.videoDrivers = [
        "amdgpu"
        "nvidia"
      ];

      hardware.graphics = {
        enable = true;
        enable32Bit = true;
        # Mesa is already included by `hardware.graphics.enable = true`; keep
        # `nvidia-vaapi-driver` available for explicit `LIBVA_DRIVER_NAME=nvidia` offload.
        extraPackages = with pkgs; [
          nvidia-vaapi-driver
        ];
      };

      hardware.nvidia = {
        # Open kernel modules are REQUIRED for RTX 50-series (Blackwell)
        open = true;
        modesetting.enable = true;

        # Use Chaotic-Nyx's CachyOS-patched & cached NVIDIA driver (620.x+) matching linuxPackages_cachyos
        package = config.boot.kernelPackages.nvidiaPackages.cachyos;

        # Power management & D3cold runtime PM
        powerManagement = {
          enable = true;
          finegrained = true;
        };

        # Dynamic Boost (+15W: 100W -> 115W) — D3cold verified on FA608UM, and asusd
        # disables `nvidia-powerd` on battery (`disable_nvidia_powerd_on_battery: true`).
        dynamicBoost.enable = true;

        nvidiaSettings = true;

        # PRIME Offload (verify PCI bus IDs via `lspci` on first boot!)
        prime = {
          offload = {
            enable = true;
            enableOffloadCmd = true; # Provides `nvidia-offload`
          };
          # Verify with `lspci -d ::03xx` on first boot (NOTE: NixOS uses DECIMAL, not hex!
          # e.g. lspci `c5:00.0` -> `PCI:197:0:0`, `06:00.0` -> `PCI:6:0:0`):
          amdgpuBusId = "PCI:6:0:0";
          nvidiaBusId = "PCI:1:0:0";
        };
      };

      # --- Cardwire (OGC eBPF + BPF LSM hybrid GPU manager; replaces supergfxctl) ---
      # Requires `lsm=...,bpf` in boot.kernelParams (configured automatically by cardwired).
      # Keep `battery_auto_switch = false` so `wlroots`/`umbriel` always sees `/dev/dri/card1`
      # at startup — otherwise booting on battery blocks `card1` and mid-session HDMI hotplug
      # requires logout/login. RTX 5060 still sleeps in D3cold in Hybrid mode.
      services.cardwired = {
        enable = true;
        settings = {
          battery_auto_switch = false;
          battery_auto_switch_mode = "hybrid";
          external_display_auto_switch = true;
        };
      };

      environment.systemPackages = with pkgs; [
        vulkan-tools
        mesa-demos
        nvtop
      ];
    };
}
