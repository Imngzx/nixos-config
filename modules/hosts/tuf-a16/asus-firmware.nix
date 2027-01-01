{
  flake.modules.nixos.host-tuf-a16 =
    { pkgs, ... }:
    {
      # ============================================================================
      # ASUS Firmware (`asus-armoury` mainline 6.19+), asusd & Aura RGB
      # ============================================================================

      # Disable asusd's own profile auto-switching so it never races with PPD.
      # Schema matches OpenGamingCollective/asusctl 6.5.0 (`asusd/src/config.rs`).
      services.asusd = {
        enable = true;
        asusdConfig.text = ''
          (
              charge_control_end_threshold: 80,
              base_charge_control_end_threshold: 80,
              disable_nvidia_powerd_on_battery: true,
              ac_command: "",
              bat_command: "",
              platform_profile_linked_epp: false,
              platform_profile_on_battery: Quiet,
              change_platform_profile_on_battery: false,
              platform_profile_on_ac: Balanced,
              change_platform_profile_on_ac: false,
              profile_quiet_epp: Power,
              profile_balanced_epp: BalancePower,
              profile_custom_epp: Performance,
              profile_performance_epp: Performance,
              ac_profile_tunings: {},
              dc_profile_tunings: {},
              armoury_settings: {
                  PanelOverdrive: 1,
              },
          )
        '';
      };

      environment = {
        # asusctl 6.5.0's bundled aura_support.ron lacks FA608UMI and falls back to Static only.
        # Note: nixpkgs `services.asusd.userLedModesConfig` writes the older hyphenated path
        # `asusd-user-ledmodes.ron`, whereas asusd 6.5.0 reads `asusd_user_ledmodes.ron`.
        etc."asusd/asusd_user_ledmodes.ron".text = ''
          ([
              (
                  device_name: "FA608UMI",
                  product_id: "",
                  layout_name: "fa608",
                  basic_modes: [Static, Breathe, RainbowCycle, Pulse],
                  basic_zones: [],
                  advanced_type: r#None,
                  power_zones: [Keyboard],
              ),
          ])
        '';

        systemPackages = [
          pkgs.asusctl # Includes both `asusctl` and `rog-control-center`
        ];
      };

      # Windows Dynamic Lighting (HID LampArray) leaves the FA608 ITE51368 (0B05:19B6)
      # I2C-HID keyboard controller out of autonomous/EC mode across reboots, disabling
      # both asusctl and Fn backlight keys. Send feature report 0x46=1 (70,1) on boot.
      systemd.services.asus-kbd-autonomous-mode = {
        description = "Restore ASUS FA608 ITE51368 keyboard controller to autonomous EC mode";
        after = [ "asusd.service" ];
        wantedBy = [ "multi-user.target" ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          ExecStart = "${pkgs.hidapitester}/bin/hidapitester --vidpid 0B05/19B6 --open --send-feature 70,1";
        };
      };
    };
}
