# nixos-config — AI Development & Maintenance Guidelines

> **Purpose:** Hard rules for maintaining this dendritic `flake-parts` NixOS flake. Read this, then read `flake.nix`, `modules/hosts/<host>/default.nix`, and the target aspect module — the Nix source is the single source of truth.

---

## 1. Scope & Repo Boundaries

- **System-level only.** This repo manages NixOS system packages, kernel, hardware, services, portals, and greeter.
- **User dotfiles stay in `~/dian.files` (`dotter`).** Do NOT merge `~/.config/*` files into this repo, do NOT add Home Manager / `hjem` / systemd git-clone bootstraps unless explicitly requested, and do NOT run `~/dian.files/scripts/install-system.sh` on NixOS.
- **Strict host/module separation (dendritic `flake-parts` + `import-tree`):**
  - Every `.nix` file under `modules/` (except files/dirs prefixed with `_`) is auto-imported as a `flake-parts` module via `import-tree`.
  - `modules/{core,desktop,software}/` MUST stay 100% host-agnostic (no hostname, no GPU bus IDs, no ASUS-only or Wi-Fi-card-only tweaks). Core modules contribute to `nixos.base`; desktop/software modules declare `flake.modules.nixos.<aspect>`.
  - `modules/hosts/<host>/` owns all machine-specific hardware (`_hardware-configuration.nix`, `hardware.nix`, `gpu.nix`, `asus-firmware.nix`, `power.nix`, `suspend.nix`, `hotkeys.nix`, `wifi.nix`), typed `machine.*` identity, kernel override, and `flake.nixosConfigurations.<host>`.

## 2. Flake & Binary Cache Rules

- **No `nixConfig` in `flake.nix`.** Configure binary caches exclusively in `modules/core/nix.nix` via `nix.settings.extra-substituters` / `extra-trusted-public-keys` (Chaotic-Nyx appends `https://nyx-cache.chaotic.cx/` via its own NixOS module).
- **Keep `nixpkgs.url` on `https://channels.nixos.org/nixos-unstable/nixexprs.tar.xz`.**
- **Never add `inputs.nixpkgs.follows = "nixpkgs"` to Cachix-backed flakes** (`chaotic`, `noctalia-greeter`, `neovim-nightly-overlay`, `sonora`). Doing so changes derivation hashes and forces local compilation. (`pollen` is built locally and uses `inputs.nixpkgs.follows = "nixpkgs"` per upstream docs.)
- **Keep `noctalia-greeter` on its `/cachix` branch** and install `neovim-nightly-overlay` via `packages.<system>.default` (not `overlays.default`) for guaranteed cache hits.

## 3. Intentional Choices (Do Not Undo Unless Asked)

- **Pollen Wayland stack (no KDE Plasma DE):** `greetd` + `noctalia-greeter` (login), `pollen` (`umbriel`, `xdg-desktop-portal-umbriel`, `pollen-desktop`, `pollen-settings`, `pollen-greeter` lock screen, `pollen-calc`, `pollen-session`, and `luciole` as default file manager and `FileChooser` portal backend).
- **Excluded packages:** Do NOT add `rex`, `herdr`, `herdr-app`, `dolphin`, or `firefox` (Helium Browser is used instead; Okular and Gwenview are the only standalone KDE apps).
- **CachyOS stack:** `pkgs.linuxPackages_cachyos` + `nvidiaPackages.cachyos` (`open = true`) + `ananicy-rules-cachyos_git` + `proton-cachyos-bin_x86_64_v3` via `chaotic-cx/nyx`, paired with `services.scx-loader` (`scx_cake`) and `modules/core/cachyos-optimizations.nix`.
- **Hybrid GPU (`tuf-a16`):** `D3cold` is verified on real hardware and `hardware.nvidia.dynamicBoost.enable = true` is enabled (`asusd` keeps `disable_nvidia_powerd_on_battery: true`); `services.cardwired.enable = true` owns the `lsm=...,bpf` kernel param (do not duplicate `lsm=` in `boot.nix`). Keep the NVIDIA `s2idle` suspend fixes in `gpu.nix` (`NVreg_EnableS0ixPowerManagement=1`, `NVreg_TemporaryFilePath=/var/tmp/nvidia-vram` with Btrfs `+C` NOCOW, and `SYSTEMD_SLEEP_FREEZE_USER_SESSIONS=false` on `systemd-suspend` / `systemd-suspend-then-hibernate`) to prevent `nv_drm_atomic_commit` flip timeouts on sleep.
- **Compiler priority:** `clang` uses `lib.setPrio 15` in `modules/software/dev.nix` so it never collides with `gcc` (`priority = 10`) on `bin/cc` / `bin/c++`.
- **Dual-boot safety:** Never add `disko` or destructive partitioning scripts unless explicitly requested.

## 4. Validation

Always validate after edits (zero errors and zero deprecation warnings). Prefer `iets` for fast cached evaluation/linting/diffing alongside `nix` (Lix):

```bash
nix flake check --no-build
iets eval .#nixosConfigurations.tuf-a16.config.system.build.toplevel.drvPath
# Also verify `vm` and `wsl` when editing shared core/desktop/software modules:
# iets eval .#nixosConfigurations.vm.config.system.build.toplevel.drvPath
# iets eval .#nixosConfigurations.wsl.config.system.build.toplevel.drvPath
```

On the target NixOS machine, use `nh os switch` for daily rebuilds, `iets diff` to inspect derivation diffs, and `nvd` to inspect generation diffs.

## 5. Committing

- Stage specific paths only (`git add <paths>`); never `git add -A` or `git add .`.
- Keep commits atomic by logical unit using Conventional Commits (`feat(scope):`, `fix(scope):`, `config(scope):`, `refactor(scope):`, `docs:`, `chore:`).
- Never push to a remote unless explicitly asked.
