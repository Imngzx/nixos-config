{
  flake.modules.nixos.host-tuf-a16 = {
    imports = [ ./_hardware-configuration.nix ];
  };
}
