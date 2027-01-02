{
  nixos.base =
    { pkgs, ... }:
    {
      security = {
        rtkit.enable = true;
        polkit = {
          enable = true;
          enablePkexecWrapper = true;
        };
        sudo.wheelNeedsPassword = true;

        # Auto-unlock gnome-keyring on greetd and TTY login (per shared/greeter-and-keyring.md)
        pam.services = {
          greetd.enableGnomeKeyring = true;
          login.enableGnomeKeyring = true;
        };
      };

      # Keyring + Secret Service + GUI manager + GPG agent (for git commit signing)
      services.gnome.gnome-keyring.enable = true;
      programs.seahorse.enable = true;
      programs.gnupg.agent = {
        enable = true;
        enableSSHSupport = false; # Keep gnome-keyring as SSH_AUTH_SOCK
        pinentryPackage = pkgs.pinentry-gnome3;
      };

      # Authentication prompts are handled by Pollen's polkit agent
      # (`pollen-polkit.service` from `pollen-session` / `pollen-desktop`).

      environment.systemPackages = [
        pkgs.libsecret
        pkgs.gnupg
        pkgs.pinentry-gnome3
      ];
    };
}
