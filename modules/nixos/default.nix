{
  config,
  lib,
  ...
}: {
  imports = [
    ./connectivity
    ./desktop
    ./security
    ./services
    ./storage
    ./system.nix
    ./utils
    ./virtualization
  ];
}