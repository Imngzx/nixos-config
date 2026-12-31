{
  flake.modules.nixos.host-tuf-a16 = {
    imports = [ ./_hardware-configuration.nix ];

    # Btrfs NVMe tuning (merged with generated subvol options in _hardware-configuration.nix)
    fileSystems = {
      "/".options = [
        "compress=zstd"
        "noatime"
      ];
      "/nix".options = [
        "compress=zstd"
        "noatime"
      ];
      "/home".options = [
        "compress=zstd"
        "noatime"
      ];
    };
  };
}
