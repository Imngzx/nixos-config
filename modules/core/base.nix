{ lib, ... }:
{
  options.nixos.base = lib.mkOption {
    type = lib.types.deferredModule;
    default = { };
    description = "Shared host-agnostic NixOS defaults composed by every host.";
  };

  config = {
    flake.modules.generic.machine-options = ./_machine-options.nix;

    nixos.base = {
      imports = [ ./_machine-options.nix ];

      # Expose PATH binaries under /bin and /usr/bin for scripts with hardcoded shebangs
      services.envfs.enable = true;
    };
  };
}
