{
  nixos.base =
    { pkgs, ... }:
    {
      security = {
        rtkit.enable = true;
        polkit.enable = true;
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

      # Polkit authentication agent for DE-less Umbriel
      systemd.user.services.polkit-gnome-authentication-agent-1 = {
        description = "polkit-gnome-authentication-agent-1";
        wantedBy = [ "graphical-session.target" ];
        wants = [ "graphical-session.target" ];
        after = [ "graphical-session.target" ];
        serviceConfig = {
          Type = "simple";
          ExecStart = "${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1";
          Restart = "on-failure";
          RestartSec = 1;
          TimeoutStopSec = 10;
        };
      };

      environment.systemPackages = [
        pkgs.libsecret
        pkgs.gnupg
        pkgs.pinentry-gnome3
      ];
    };
}
