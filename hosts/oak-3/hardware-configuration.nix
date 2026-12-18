{
  config,
  lib,
  pkgs,
  modulesPath,
  ...
}: {
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
  ];

  # System76 Meerkat (meer6): Intel Tiger Lake-U (i3-1115G4 / i5-1135G7 /
  # i7-1165G7), Intel UHD graphics, i225-LM ethernet (igc), AX201 Wi-Fi/BT
  # (iwlwifi), single M.2 NVMe. There is no meer6 module in nixos-hardware,
  # so this is hand-written in nixos-generate-config style -- when the host
  # is up, run nixos-generate-config and diff against this file.
  boot.initrd.availableKernelModules = ["xhci_pci" "thunderbolt" "nvme" "usbhid" "usb_storage" "sd_mod" "ext4"];
  boot.initrd.kernelModules = [];
  boot.kernelModules = ["kvm-intel"];
  boot.kernel.sysctl = {"vm.swappiness" = 10;};
  boot.extraModulePackages = [];

  # Compressed in-RAM swap for fast overflow handling
  zramSwap = {
    enable = true;
    memoryPercent = 25;
  };

  # Enables DHCP on each ethernet and wireless interface. In case of scripted networking
  # (the default) this is the recommended approach. When using systemd-networkd it's
  # still possible to use this option, but it's recommended to use it in conjunction
  # with explicit per-interface declarations with `networking.interfaces.<interface>.useDHCP`.
  networking.useDHCP = lib.mkDefault true;
  # networking.interfaces.enp1s0.useDHCP = lib.mkDefault true;

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware.cpu.intel.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
  hardware.enableAllFirmware = lib.mkDefault true;

  # Intel U-series CPU in a tiny chassis.
  services.thermald.enable = lib.mkDefault true;

  # System76 out-of-tree kernel modules and firmware daemon (BIOS updates
  # from the OS). The power daemon is left off: this is a headless,
  # AC-powered desktop and system76-power conflicts with
  # power-profiles-daemon.
  hardware.system76.kernel-modules.enable = true;
  hardware.system76.firmware-daemon.enable = true;
}
