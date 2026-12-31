{ config, self, ... }:
{
  nixos.base.imports = [ config.flake.modules.nixos.core-users ];

  flake.modules.nixos.core-users =
    { config, pkgs, ... }:
    let
      inherit (config.machine) username;
      avatar = self + "/assets/avatar.jpg";
      accountsUserConfig = pkgs.writeText "accountsservice-${username}" ''
        [User]
        Icon=/var/lib/AccountsService/icons/${username}
        SystemAccount=false
      '';
    in
    {
      programs.fish.enable = true;

      users.users.${username} = {
        isNormalUser = true;
        description = config.machine.userDescription;
        shell = pkgs.fish;
        extraGroups = [
          "wheel"
          "networkmanager"
          "video"
          "render"
          "i2c"
          "input"
          "audio"
          "gamemode"
        ];
      };

      # System profile picture (picked up by noctalia-greeter / AccountsService and ~/.face)
      systemd.tmpfiles.rules = [
        "d /var/lib/AccountsService/icons 0755 root root -"
        "d /var/lib/AccountsService/users 0755 root root -"
        "L+ /var/lib/AccountsService/icons/${username} - - - - ${avatar}"
        "C+ /var/lib/AccountsService/users/${username} 0600 root root - ${accountsUserConfig}"
        "L+ /home/${username}/.face - ${username} users - ${avatar}"
      ];

      time.timeZone = config.machine.timeZone;
      i18n.defaultLocale = config.machine.locale;
    };
}
