{ inputs, config, ... }:
let
  m = config.flake.modules;
in
{
  flake.nixosConfigurations.wsl = inputs.nixpkgs.lib.nixosSystem {
    modules = [
      m.nixos.host-wsl
    ];
  };

  flake.modules.nixos.host-wsl =
    { config, pkgs, ... }:
    {
      imports = [
        inputs.nixos-wsl.nixosModules.default
        m.generic.machine-options

        # --- Universal Core (no bare-metal boot, CachyOS kernel, NetworkManager, or PipeWire) ---
        m.nixos.core-nix
        m.nixos.core-users

        # --- CLI & Dev Stack (mirrors ~/dian.files `cli` + `dev` + `tmux`) ---
        m.nixos.cli
        m.nixos.dev
      ];

      # --- Typed Host Identity ---
      machine = {
        username = "alice";
        userDescription = "Alice";
        hostname = "nixos-wsl";
        system = "x86_64-linux";
        stateVersion = "26.11";
        timeZone = "Asia/Kuala_Lumpur";
        locale = "en_US.UTF-8";
        flakePath = "/home/alice/nixos-config";
      };

      nixpkgs.hostPlatform = config.machine.system;
      networking.hostName = config.machine.hostname;
      system.stateVersion = config.machine.stateVersion;

      # --- NixOS-WSL ---
      wsl = {
        enable = true;
        defaultUser = config.machine.username;
        startMenuLaunchers = true;
        useWindowsDriver = true;
        interop.register = true;
        wslConf.interop.appendWindowsPath = true; # Needed by deploy-noctty-wsl.sh / deploy-rex-wsl.sh
      };

      security.sudo.wheelNeedsPassword = true;

      # --- GPG Agent with curses pinentry (matches GPG_TTY setup in dian.files/configs/fish/config.fish) ---
      programs.gnupg.agent = {
        enable = true;
        enableSSHSupport = false;
        pinentryPackage = pkgs.pinentry-curses;
      };

      # --- WSL-specific tools (Windows runs noctty/rex; WSL runs tmux + CLI/dev) ---
      environment.systemPackages = with pkgs; [
        tmux
        gnupg
        pinentry-curses
      ];
    };
}
