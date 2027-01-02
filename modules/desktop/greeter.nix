{ inputs, ... }:
{
  flake.modules.nixos.greeter =
    {
      config,
      lib,
      ...
    }:
    {
      imports = [
        inputs.pollen.nixosModules.pollen-login
      ];

      # ============================================================================
      # Display Manager: Pollen Login (native Umbriel + pollen-greeter Wayland login)
      # ============================================================================

      services.accounts-daemon.enable = true;

      services.displayManager.pollen-login = {
        enable = true;
        keyring = "gnome";
      };

      # Ensure the greeter account can access DRM/render nodes
      users.users = lib.mkIf config.services.displayManager.pollen-login.enable {
        pollen-greeter.extraGroups = [
          "video"
          "render"
        ];
      };

      # Boot-menu TTY rescue entry if a bleeding-edge compositor/greeter/GPU update breaks login
      specialisation.tty.configuration = {
        services.displayManager.pollen-login.enable = lib.mkForce false;
      };
    };
}
