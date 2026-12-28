{ inputs, ... }:
{
  flake.modules.nixos.greeter =
    { pkgs, ... }:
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
            path = "${pkgs.bibata-cursors}/share/icons/Bibata-Modern-Ice";
          };
          keyboard.layout = "us";
        };
      };

      # Ensure the greeter user can access DRM/render nodes
      users.users.greeter.extraGroups = [
        "video"
        "render"
      ];
    };
}
