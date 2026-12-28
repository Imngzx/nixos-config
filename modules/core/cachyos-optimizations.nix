{
  nixos.base =
    { pkgs, ... }:
    {
      # ============================================================================
      # CachyOS Optimizations & Settings (ported directly from CachyOS-Settings)
      # Mirrors:
      #   - 70-cachyos-settings.conf (sysctl)
      #   - ntsync.conf (Wine/Proton NT sync primitives)
      #   - blacklist.conf (watchdog timers: sp5100_tco, iTCO_wdt, wdat_wdt)
      #   - thp.conf & coredump.conf (tmpfiles)
      #   - 40-hpet, 50-sata, 60-ioschedulers, 61-writeback-limits, 99-cpu-dma-latency (udev)
      #   - 20-audio.conf (realtime audio PAM limits)
      #   - 00-journal-size.conf (50 MB journald cap) + tmpfs /tmp
      #   - zramSwap (zstd), ananicy-cpp + cachyos rules, scx_cake (scx-loader)
      # ============================================================================

      # --- 1. Kernel Modules & Watchdog Blacklist ---
      boot.kernelModules = [
        "ntsync" # Hardware-level Wine/Proton synchronization primitives
        "tcp_bbr"
      ];

      boot.blacklistedKernelModules = [
        "iTCO_wdt"
        "sp5100_tco" # AMD Ryzen watchdog timer
        "wdat_wdt"
      ];

      # --- 2. Sysctl Tuning (70-cachyos-settings.conf + Gaming/Network) ---
      boot.kernel.sysctl = {
        # VM, ZRAM & writeback
        "vm.swappiness" = 100;
        "vm.vfs_cache_pressure" = 50;
        "vm.dirty_ratio" = 10;
        "vm.dirty_background_ratio" = 3;
        "vm.dirty_writeback_centisecs" = 1500;
        "vm.page-cluster" = 0;
        "vm.max_map_count" = 2147483642; # Required for modern games / Proton / Wine
        "vm.watermark_boost_factor" = 0;
        "vm.watermark_scale_factor" = 125;

        # Kernel, file handles & safety
        "fs.file-max" = 2097152;
        "kernel.nmi_watchdog" = 0;
        "kernel.unprivileged_userns_clone" = 1;
        "kernel.kptr_restrict" = 2;
        "kernel.sysrq" = 176; # Safe sync/remount/reboot on hang
        "kernel.split_lock_mitigate" = 0; # Prevents FPS stutters in some games

        # Network (BBR + CAKE + low latency)
        "net.core.netdev_max_backlog" = 4096;
        "net.core.default_qdisc" = "cake";
        "net.ipv4.tcp_congestion_control" = "bbr";
        "net.ipv4.tcp_fastopen" = 3;
        "net.ipv4.tcp_ecn" = 1;
        "net.ipv4.tcp_mtu_probing" = 1;
        "net.ipv4.tcp_timestamps" = 0;
      };

      # --- 3. ZRAM (zstd, 100% RAM equivalent — ideal for 16 GiB DDR5) ---
      zramSwap = {
        enable = true;
        algorithm = "zstd";
        memoryPercent = 100;
        priority = 100;
      };

      # --- 4. Transparent Huge Pages (CachyOS thp.conf) & Coredump Retention ---
      systemd.tmpfiles.rules = [
        "w! /sys/kernel/mm/transparent_hugepage/enabled - - - - madvise"
        "w! /sys/kernel/mm/transparent_hugepage/defrag - - - - madvise"
        "w! /sys/kernel/mm/transparent_hugepage/shmem_enabled - - - - advise"
        "e /var/lib/systemd/coredump - - - 3d"
      ];

      # --- 5. Udev Rules (I/O schedulers, writeback caps, SATA ALPM, audio latency) ---
      services.udev.extraRules = ''
        # 60-ioschedulers.rules
        ACTION=="add|change", KERNEL=="nvme[0-9]*", ATTR{queue/rotational}=="0", ATTR{queue/scheduler}="none"
        ACTION=="add|change", KERNEL=="sd[a-z]*|mmcblk[0-9]*", ATTR{queue/rotational}=="0", ATTR{queue/scheduler}="mq-deadline"
        ACTION=="add|change", KERNEL=="sd[a-z]*", ATTR{queue/rotational}=="1", ATTR{queue/scheduler}="bfq"

        # 61-writeback-limits.rules (prevent slow USB/SD/HDD drives from stalling sync/umount)
        ACTION=="add|change", SUBSYSTEM=="block", ENV{DEVTYPE}=="disk", ATTR{removable}=="1", ATTR{bdi/strict_limit}="1", ATTR{bdi/max_bytes}="268435456"
        ACTION=="add|change", SUBSYSTEM=="block", ENV{DEVTYPE}=="disk", KERNEL=="sd[a-z]*", ATTR{queue/rotational}=="1", ATTR{bdi/strict_limit}="1", ATTR{bdi/max_bytes}="268435456"
        ACTION=="add|change", SUBSYSTEM=="block", ENV{DEVTYPE}=="disk", KERNEL=="mmcblk[0-9]*", ATTR{bdi/strict_limit}="1", ATTR{bdi/max_bytes}="268435456"
        ACTION=="add|change", SUBSYSTEM=="block", ENV{DEVTYPE}=="disk", ENV{ID_BUS}=="usb", ATTR{bdi/strict_limit}="1", ATTR{bdi/max_bytes}="16777216"

        # 50-sata.rules
        ACTION=="add", SUBSYSTEM=="scsi_host", KERNEL=="host*", ATTR{link_power_management_supported}=="1", ATTR{link_power_management_policy}=="*", ATTR{link_power_management_policy}="max_performance"

        # 40-hpet-permissions.rules & 99-cpu-dma-latency.rules
        KERNEL=="rtc0", GROUP="audio"
        KERNEL=="hpet", GROUP="audio"
        DEVPATH=="/devices/virtual/misc/cpu_dma_latency", OWNER="root", GROUP="audio", MODE="0660"
      '';

      # --- 6. Realtime Audio PAM Limits (20-audio.conf) ---
      security.pam.loginLimits = [
        {
          domain = "@audio";
          type = "-";
          item = "rtprio";
          value = "99";
        }
        {
          domain = "@audio";
          type = "-";
          item = "nice";
          value = "-11";
        }
      ];

      # --- 7. Ananicy-cpp with Bleeding-Edge CachyOS Rules (Chaotic-Nyx) ---
      services.ananicy = {
        enable = true;
        package = pkgs.ananicy-cpp;
        rulesProvider = pkgs.ananicy-rules-cachyos_git;
      };

      # --- 8. sched_ext Userspace Scheduler (`scx_cake` via scx-loader) ---
      services.scx-loader = {
        enable = true;
        config = {
          default_sched = "scx_cake";
          default_mode = "Auto";
        };
      };

      # --- 9. Systemd / Logind & Boot-Time Tweaks (CachyOS 00-timeout, 10-limits, 20-mount-ratelimit) ---
      services.logind.settings.Login = {
        UserStopDelaySec = 0;
      };

      systemd.settings.Manager = {
        DefaultTimeoutStopSec = "10s";
        DefaultLimitNOFILE = "2048:2097152";
      };

      # Prevents systemd from throttling Btrfs subvolume mounts right after switch-root
      systemd.managerEnvironment = {
        SYSTEMD_DEFAULT_MOUNT_RATE_LIMIT_BURST = "50";
      };

      # Don't block boot waiting for Wi-Fi to associate (saves 2-5s per boot)
      systemd.services.NetworkManager-wait-online.enable = false;

      # Skip slow man-db cache generation during system activation
      documentation.man.cache.enable = false;

      # --- 10. Reduced Disk Writes, Filesystem & SSD TRIM ---
      services.journald.settings.Journal = {
        SystemMaxUse = "50M";
      };
      boot.tmp.useTmpfs = true;
      services.fstrim.enable = true;
      boot.supportedFilesystems = [ "ntfs" ];
    };
}
