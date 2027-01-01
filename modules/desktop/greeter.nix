{ inputs, ... }:
{
  flake.modules.nixos.greeter =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      imports = [
        inputs.noctalia-greeter.nixosModules.default
      ];

      # ============================================================================
      # Display Manager: greetd + noctalia-greeter (DE-less Wayland login)
      # Matches shared/greeter-and-keyring.md
      # ============================================================================

      services.accounts-daemon.enable = true;

      services.displayManager.noctalia-greeter = {
        enable = true;
        settings = {
          cursor = {
            size = 24;
            path = "${pkgs.bibata-cursors}/share/icons";
          };
          keyboard.layout = "us";
        };
      };

      # Ensure the greeter user can access DRM/render nodes
      users.users = lib.mkIf config.services.displayManager.noctalia-greeter.enable {
        greeter.extraGroups = [
          "video"
          "render"
        ];
      };

      # Boot-menu TTY rescue entry if a bleeding-edge compositor/greeter/GPU update breaks login
      specialisation.tty.configuration = {
        services.displayManager.noctalia-greeter.enable = lib.mkForce false;
      };
    };
}
