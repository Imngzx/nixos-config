{
  pkgs,
  ...
}:
let
  avatar = ../../assets/avatar.jpg;
  accountsUserConfig = pkgs.writeText "accountsservice-alice" ''
    [User]
    Icon=/var/lib/AccountsService/icons/alice
    SystemAccount=false
  '';
in
{
  programs.fish.enable = true;

  users.users.alice = {
    isNormalUser = true;
    description = "Alice";
    shell = pkgs.fish;
    extraGroups = [
      "wheel"
      "networkmanager"
      "video"
      "render"
      "input"
      "audio"
      "gamemode"
    ];
  };

  # System profile picture (picked up by noctalia-greeter / AccountsService and ~/.face)
  systemd.tmpfiles.rules = [
    "d /var/lib/AccountsService/icons 0755 root root -"
    "d /var/lib/AccountsService/users 0755 root root -"
    "L+ /var/lib/AccountsService/icons/alice - - - - ${avatar}"
    "C+ /var/lib/AccountsService/users/alice 0600 root root - ${accountsUserConfig}"
    "L+ /home/alice/.face - alice users - ${avatar}"
  ];

  # Timezone & Locale (adjust timeZone if needed)
  time.timeZone = "Asia/Shanghai";
  i18n.defaultLocale = "en_US.UTF-8";
}
