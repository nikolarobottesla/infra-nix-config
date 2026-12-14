{
  config,
  inputs,
  lib,
  pkgs,
  options,
  ...
}: let
  device-name = "15TH-TURTLE";
  userName = "igor";
in {
  imports = [
    inputs.disko.nixosModules.disko
    ./disko-config.nix
    ./hardware-configuration.nix
    # comment in after rclone config
    (import ../../modules/rclone {
      userName = userName;
      remote-name = "pcloud";
    })
    # (import ../../modules/rclone {
    #   userName = userName;
    #   remote-name = "onedrive";
    # })
  ];

  # Use the systemd-boot EFI boot loader.
  boot.loader.systemd-boot.enable = true;

  networking.hostName = device-name; # Define your hostname
  
  my.desktop-base.enable = true;
  my.desktop-base.userName = userName;
  my.desktop-dev.enable = true;
  my.desktop-dev.userName = userName;
  # my.gaming.enable = true;
  # my.gaming.userName = userName;

  # CPU Parakeet dictation: ScrollLock toggles streaming.
  my.voxtype = {
    enable = true;
    userName = userName;
  };

  # remove if ever re-installing to adopt new (26.05) default profile directory
  home-manager.users."${userName}".programs.firefox.configPath = ".mozilla/firefox";

  services.tailscale.useRoutingFeatures = "client";
  services.tailscale.extraSetFlags = [
    "--accept-routes"
  ];

  # Copy the NixOS configuration file and link it from the resulting system
  # (/run/current-system/configuration.nix). This is useful in case you
  # accidentally delete configuration.nix.
  # system.copySystemConfiguration = true;

  # This option defines the first version of NixOS you have installed on this particular machine,
  # and is used to maintain compatibility with application data (e.g. databases) created on older NixOS versions.
  #
  # Most users should NEVER change this value after the initial install, for any reason,
  # even if you've upgraded your system to a new NixOS release.
  #
  # This value does NOT affect the Nixpkgs version your packages and OS are pulled from,
  # so changing it will NOT upgrade your system.
  #
  # This value being lower than the current NixOS release does NOT mean your system is
  # out of date, out of support, or vulnerable.
  #
  # Do NOT change this value unless you have manually inspected all the changes it would make to your configuration,
  # and migrated your data accordingly.
  #
  # For more information, see `man configuration.nix` or https://nixos.org/manual/nixos/stable/options#opt-system.stateVersion .
  system.stateVersion = "23.11"; # Did you read the comment?
}
