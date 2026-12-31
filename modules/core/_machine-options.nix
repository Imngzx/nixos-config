{ config, lib, ... }:
{
  options.machine = {
    username = lib.mkOption {
      type = lib.types.str;
      default = "alice";
      description = "Primary normal user account name.";
    };

    userDescription = lib.mkOption {
      type = lib.types.str;
      default = "Alice";
      description = "Display name / GECOS description for the primary user.";
    };

    hostname = lib.mkOption {
      type = lib.types.str;
      description = "Networking hostname.";
    };

    system = lib.mkOption {
      type = lib.types.str;
      default = "x86_64-linux";
      description = "Nixpkgs hostPlatform system string.";
    };

    stateVersion = lib.mkOption {
      type = lib.types.str;
      description = "NixOS system.stateVersion (never change after initial install).";
    };

    timeZone = lib.mkOption {
      type = lib.types.str;
      default = "Asia/Kuala_Lumpur";
      description = "System timezone.";
    };

    locale = lib.mkOption {
      type = lib.types.str;
      default = "en_US.UTF-8";
      description = "Default system locale.";
    };

    flakePath = lib.mkOption {
      type = lib.types.str;
      default = "/home/${config.machine.username}/nixos-config";
      description = "Local filesystem path to this NixOS flake (used by nh).";
    };
  };

  config = {
    nixpkgs.hostPlatform = config.machine.system;
    networking.hostName = config.machine.hostname;
    system.stateVersion = config.machine.stateVersion;
  };
}
