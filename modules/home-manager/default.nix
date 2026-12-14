{ config,
  lib,
  pkgs,
  ... }:
{
    imports = [
    # ./desktop.nix
    ./opencode.nix
    ./voxtype.nix
  ];

  home-manager.useGlobalPkgs = true;
  home-manager.useUserPackages = true;
}