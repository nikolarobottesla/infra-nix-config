{
  config,
  home-manager,
  inputs,
  lib,
  options,
  pkgs,
  ...
}: let
  hostName = "oak-3";
  userName = "deer";
  domain = "${hostName}.stork-galaxy.ts.net";
in {
  imports = [
    inputs.disko.nixosModules.disko
    ./disko-config.nix
    ./hardware-configuration.nix
  ];

  # Use the systemd-boot EFI boot loader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.supportedFilesystems = ["ntfs"];

  # enable clamav with services
  # semi-active-av.enable = true;

  networking.hostName = "${hostName}"; # Define your hostname.
  networking.wireless.enable = lib.mkForce false;
  networking.networkmanager.enable = true; # Easiest to use and most distros use this by default.

  # Set your time zone.
  time.timeZone = "America/Chicago";

  # Select internationalisation properties.
  i18n.defaultLocale = "en_US.UTF-8";
  console = {
    # font = "Lat2-Terminus16";
    keyMap = "us";
  };

  my.dev.enable = true;
  my.dev.userName = userName;

  my.user.userName = userName;

  home-manager.users."${userName}" = lib.mkMerge [
    (import ../../home-manager/home.nix)
    {
      # The state version is required and should stay at the version you
      # originally installed.
      home.stateVersion = "26.11";
    }
  ];

  # List packages installed in system profile. To search, run:
  # $ nix search wget
  environment.systemPackages = with pkgs; [
    e2fsprogs
    hddtemp
    iotop
    # podman-compose
    smartmontools
  ];

  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.

  programs.gnupg.agent = {
    enable = true;
    enableSSHSupport = true;
  };
  programs.mtr.enable = true; # network diagnostic tool combining ping and traceroute
  # Run unpatched dynamic binaries on NixOS, e.g. vscode server
  programs.nix-ld.enable = true;

  # List services that you want to enable:

  services.btrfs.autoScrub = {
    enable = true;
    interval = "monthly";
    fileSystems = ["/"]; # single-disk host: scrub the OS btrfs (covers /srv too)
  };

  # code-server needs a host-local secrets.yaml (hashed password), encrypted
  # to oak-3's age key. That key only exists once the host is installed
  # (derived from /etc/ssh/ssh_host_ed25519_key), so create secrets.yaml and
  # the .sops.yaml creation rule for oak-3 after first install, then
  # uncomment (see hosts/oak-2/default.nix):
  #
  # sops.secrets = {
  #   code-server-hashed-pass = {
  #     sopsFile = ./secrets.yaml;
  #   };
  # };
  #
  # my.code-server = {
  #   enable = true;
  #   userName = userName;
  #   host = domain;
  #   hashedPasswordFile = config.sops.secrets.code-server-hashed-pass.path;
  # };

  # Open ports in the firewall.
  # networking.firewall.allowedTCPPorts = [ ... ];
  # networking.firewall.allowedUDPPorts = [ ... ];
  # Or disable the firewall altogether.
  # networking.firewall.enable = false;

  # virtualisation = {
  #   oci-containers.backend = "podman";
  #   podman = {
  #     enable = true;
  #
  #     # Create a `docker` alias for podman, to use it as a drop-in replacement
  #     dockerCompat = true;
  #
  #     # Required for containers under podman-compose to be able to talk to each other.
  #     defaultNetwork.settings.dns_enabled = true;
  #   };
  # };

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
  system.stateVersion = "26.11"; # Did you read the comment?
}
