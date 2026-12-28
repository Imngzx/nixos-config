{
  pkgs,
  ...
}:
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

  # Timezone & Locale (adjust timeZone if needed)
  time.timeZone = "Asia/Shanghai";
  i18n.defaultLocale = "en_US.UTF-8";
}
