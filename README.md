# nixos-tuf-a16

> [!WARNING]
> **Still in alpha mode** — untested on target hardware until the ASUS TUF A16 (`FA608UM`) arrives (`_hardware-configuration.nix` and GPU PCI bus IDs still need first-boot verification).

Modular, bleeding-edge NixOS flake for the **ASUS TUF Gaming A16 (2025) `FA608UM`** (AMD Ryzen 7 260 Zen 4 + Radeon 780M + NVIDIA RTX 5060 Laptop GPU).

Built as a **standalone system-level NixOS config**, kept completely separate from **`~/dian.files`** (which continues to manage user-level dotfiles via `dotter`, excluding `rex`, `herdr`, and `herdr-app`).

## Highlights

- **Engine & CLI:** `Lix` + `nh` (`nh os switch` / `nh clean`) + `iets` + `nix-ld` + `comma` (`nix-index-database`) + `direnv`/`nix-direnv`.
- **Source Safety Net:** Every generation pins its exact flake source at `/run/current-system/src`.
- **Kernel & CachyOS Stack:**
  - `chaotic-cx/nyx` (`pkgs.linuxPackages_cachyos` — prebuilt CachyOS kernel with Chaotic-Nyx public binary cache, mainline `asus-armoury` 6.19+ & `sched_ext`).
  - Declarative CachyOS optimizations in `modules/core/cachyos-optimizations.nix` (`sysctl`, `ntsync`, `zramSwap` zstd, THP, udev I/O & writeback rules, `ananicy-cpp` + `ananicy-rules-cachyos`, `scx_cake`, `journald` 50 MB cap, `tmpfs` `/tmp`, `logind` `UserStopDelaySec=0`).
- **DE-less Wayland Desktop (No KDE — Bleeding-Edge Flakes + Cachix):**
  - `greetd` + `noctalia-greeter` + `gnome-keyring` PAM auto-unlock
  - `umbriel` + `xdg-desktop-portal-umbriel` + `noctalia` v5 + **`luciole`** (main file manager & FileChooser)
  - `neovim` (nightly), `yazi`, `ghostty`, `sonora` (nightly), `zvm`
- **Hardware & Power (`modules/hosts/tuf-a16/`):**
  - `nvidia-open` (Blackwell) + `cardwire` (eBPF + `bpf` LSM, `battery_auto_switch` + `external_display_auto_switch`) for `D3cold` sleep + S0ix (`s2idle`) suspend fix; `nvidia-powerd` kept opt-in (`false`).
  - `power-profiles-daemon` + `asusd` (profile auto-switching disabled in `asusd.ron`, battery limit 80%, `PanelOverdrive: 1`) + `gamemode` 4.2 GHz `cpu-freq-cap` helper.
  - Intel AX210 (`iwlwifi power_save=0`, `iwlmvm power_scheme=1`, NetworkManager `wifi.powersave = false`).
  - `keyd` (mirrors `dian.files` layout + `Fn+F10` touchpad toggle + Copilot key remap) + `fcitx5` (`chinese-addons`, `rime`, `mozc`) + `OpenTabletDriver`.

## Repository Layout

```text
flake.nix                              # Dendritic flake-parts + import-tree entry point & inputs
modules/
  flake/                               # flake-parts.flakeModules.modules, systems, formatter
  core/                                # base (`nixos.base`), _machine-options, nix, boot, cachyos-optimizations, networking, security, audio, users
  desktop/                             # flake.modules.nixos.{greeter,umbriel,input,theming,fonts}
  software/                            # flake.modules.nixos.{terminals,cli,apps,gaming,dev}
  hosts/tuf-a16/
    default.nix                        # Host composition (`nixosConfigurations.tuf-a16` + `machine.*` identity)
    hardware.nix                       # Imports _hardware-configuration.nix into host-tuf-a16
    _hardware-configuration.nix        # Placeholder — replace via nixos-generate-config
    gpu.nix                            # AMD 780M + NVIDIA RTX 5060 (nvidia-open) + cardwire
    asus-and-power.nix                 # PPD + asusd + asusctl + cpu-freq-cap sudoers
    wifi.nix                           # Intel AX210 max-power config
```

## Notes on `cachyos-hello` & Zen 4 Apps

- **`cachyos-hello`:** Not included because it is an Arch/`pacman`-specific GUI wizard and has no NixOS port (NixOS manages kernels/packages/tweaks declaratively via this flake).
- **Zen 4 Optimized Apps:**
  - The CachyOS kernel (`pkgs.linuxPackages_cachyos`) and `proton-cachyos-bin_x86_64_v3` are pulled prebuilt from Chaotic-Nyx's binary cache (`nyx-cache.chaotic.cx`).
  - Setting `nixpkgs.hostPlatform.gcc.arch = "znver4"` globally on NixOS disables `cache.nixos.org` and forces compiling the entire OS from source locally. If you want Zen 4 optimization for specific hot packages later (e.g. `ffmpeg` or `mpv`), override just those packages via an overlay instead of the whole system.

## First-Install Steps on `FA608UM`

1. **Generate real hardware config** on the target laptop:

   ```bash
   cd ~/nixos-config
   nixos-generate-config --show-hardware-config > modules/hosts/tuf-a16/_hardware-configuration.nix
   ```

2. **Verify GPU PCI bus IDs** (`lspci -d ::03xx`, convert hex to decimal) and update `amdgpuBusId` / `nvidiaBusId` in `modules/hosts/tuf-a16/gpu.nix` if they differ.

3. **Build & switch:**

   ```bash
   sudo nixos-rebuild switch --flake .#tuf-a16 --option extra-experimental-features "nix-command flakes"
   ```

   After the first switch, `nix.settings` enables Lix, flakes, and all binary caches automatically — use **`nh os switch`** for daily rebuilds.

4. **Deploy user dotfiles separately** via `~/dian.files` (`dotter`):

   ```bash
   git clone https://github.com/Imngzx/dian.files.git ~/dian.files
   cd ~/dian.files
   # Configure .dotter/local.toml (excluding rex, herdr, herdr-app, dolphin), then:
   dotter deploy --dry-run && dotter deploy
   ```

   Remember to create `configs/umbriel/machines/tuf-a16.toml` and set `profile="balanced"` on AC in `battery-mode.sh`.

5. **Set hardware GPU MUX to Hybrid (BIOS/NVRAM, one-time):**

   ```bash
   asusctl armoury set gpu_mux_mode 1
   # then reboot so the built-in display moves to the AMD 780M iGPU
   ```

6. **First-boot verification:**
   - `cat /sys/kernel/security/lsm` (confirm `bpf` is present)
   - `cat /sys/bus/pci/devices/0000:01:00.0/power/runtime_status` (confirm `suspended` / `D3cold`)
   - `cat /sys/module/iwlwifi/parameters/power_save` (`N`) & `cat /sys/module/iwlmvm/parameters/power_scheme` (`1`)
   - `ls /sys/class/firmware-attributes/asus-armoury/attributes/`
