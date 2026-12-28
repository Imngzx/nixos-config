{
  pkgs,
  ...
}:
{
  # ============================================================================
  # CachyOS Optimizations & Settings (ported declaratively for NixOS)
  # Mirrors upstream `cachyos-settings`: sysctl, udev I/O schedulers, zram,
  # THP, ananicy-cpp + cachyos rules, sched_ext (scx_lavd), and systemd tweaks.
  # ============================================================================

  # --- 1. Sysctl Tuning (VM, Gaming, Network) ---
  boot.kernel.sysctl = {
    # VM & responsiveness
    "vm.swappiness" = 100; # Optimal for ZRAM (zstd)
    "vm.vfs_cache_pressure" = 50;
    "vm.dirty_bytes" = 268435456; # 256 MiB
    "vm.dirty_background_bytes" = 67108864; # 64 MiB
    "vm.dirty_writeback_centisecs" = 1500;
    "vm.page-cluster" = 0; # Disable swap readahead for ZRAM
    "vm.max_map_count" = 2147483642; # Required for modern games / Proton / Wine
    "vm.watermark_boost_factor" = 0;
    "vm.watermark_scale_factor" = 125;

    # Kernel & scheduler
    "kernel.nmi_watchdog" = 0;
    "kernel.unprivileged_userns_clone" = 1;
    "kernel.kptr_restrict" = 2;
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

  boot.kernelModules = [ "tcp_bbr" ];

  # --- 2. ZRAM (zstd, 100% RAM equivalent — ideal for 16 GiB single-channel DDR5) ---
  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 100;
    priority = 100;
  };

  # --- 3. Transparent Huge Pages (CachyOS default: madvise + defer+madvise) ---
  systemd.tmpfiles.rules = [
    "w /sys/kernel/mm/transparent_hugepage/enabled - - - - madvise"
    "w /sys/kernel/mm/transparent_hugepage/defrag - - - - defer+madvise"
    "w /sys/kernel/mm/transparent_hugepage/shmem_enabled - - - - advise"
  ];

  # --- 4. Udev I/O Scheduler Rules (CachyOS 60-ioschedulers.rules) ---
  services.udev.extraRules = ''
    # NVMe SSDs: none (lowest latency)
    ACTION=="add|change", KERNEL=="nvme[0-9]*", ATTR{queue/rotational}=="0", ATTR{queue/scheduler}="none"
    # SATA/SAS SSDs: mq-deadline
    ACTION=="add|change", KERNEL=="sd[a-z]*|mmcblk[0-9]*", ATTR{queue/rotational}=="0", ATTR{queue/scheduler}="mq-deadline"
    # Spinning HDDs: bfq
    ACTION=="add|change", KERNEL=="sd[a-z]*", ATTR{queue/rotational}=="1", ATTR{queue/scheduler}="bfq"
    # Allow users in video/gamemode group to adjust GPU/RTC clocks cleanly
    KERNEL=="rtc0", GROUP="audio"
    KERNEL=="hpet", GROUP="audio"
  '';

  # --- 5. Ananicy-cpp with CachyOS Process Priority Rules ---
  services.ananicy = {
    enable = true;
    package = pkgs.ananicy-cpp;
    rulesProvider = pkgs.ananicy-rules-cachyos;
  };

  # --- 6. sched_ext Userspace Scheduler (`scx_cake` via scx-loader) ---
  services.scx-loader = {
    enable = true;
    config = {
      default_sched = "scx_cake";
      default_mode = "Auto";
    };
  };

  # --- 7. Systemd / Logind Tweaks (per shared/systemd-and-console.md + CachyOS) ---
  services.logind.settings.Login = {
    UserStopDelaySec = 0;
  };

  systemd.settings.Manager = {
    DefaultTimeoutStopSec = "15s";
    DefaultLimitNOFILE = "2048:2097152";
  };

  # --- 8. Filesystem & SSD TRIM ---
  services.fstrim.enable = true;
  boot.supportedFilesystems = [ "ntfs" ];
}
