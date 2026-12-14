{...}: let
  # USB key stick holding the LUKS keyfile (unattended unlock on a headless
  # host, same pattern as oak-1/oak-2). The stick is not the internal disk:
  # the only internal disk is the NVMe below, so at install time the stick
  # will normally show up as sda -- adjust if anything else is plugged in.
  usb = "sda";
  # TODO: replace with the UUID of the ext4 partition created on the USB
  # stick (see the commented-out usb disk below). Check with:
  #   ls -l /dev/disk/by-uuid
  usbid = "00000000-0000-0000-0000-000000000000";
in {
  boot.initrd.systemd.mounts = [
    {
      wantedBy = ["cryptsetup-pre.target"];
      what = "UUID=${usbid}";
      where = "/key";
      type = "ext4";
      options = "noauto";
    }
  ];

  disko.devices = {
    disk = {
      # usb = {  # use to generate partition, then comment out
      #   type = "disk";
      #   device = "/dev/${usb}";
      #   content = {
      #     type = "gpt";
      #     partitions = {
      #       "${usb}1" = {
      #         size = "100%";
      #         content = {
      #           type = "filesystem";
      #           format = "ext4";
      #           mountpoint = "/key";
      #         };
      #       };
      #     };
      #   };
      # };
      # Single internal disk (nvme0n1): no /srv/array0 like oak-1/oak-2.
      # Service data that lived on the array goes on the /srv subvolume.
      os = {
        type = "disk";
        device = "/dev/nvme0n1";
        content = {
          type = "gpt";
          partitions = {
            ESP = {
              size = "2G";
              type = "EF00";
              content = {
                type = "filesystem";
                format = "vfat";
                mountpoint = "/boot";
                mountOptions = [
                  "defaults"
                ];
              };
            };
            luks = {
              size = "100%";
              content = {
                type = "luks";
                name = "crypted-os";
                # disable settings.keyFile if you want to use interactive password entry
                settings = {
                  allowDiscards = true;
                  keyFile = "/key/crypted-os.key"; # comment in for build
                  keyFileTimeout = 10; # initrd.systemd only
                };
                content = {
                  type = "btrfs";
                  extraArgs = ["-f"];
                  subvolumes = {
                    "@root" = {
                      mountpoint = "/";
                      mountOptions = ["compress=zstd" "noatime"];
                    };
                    "@home" = {
                      mountpoint = "/home";
                      mountOptions = ["compress=zstd" "noatime"];
                    };
                    "@nix" = {
                      mountpoint = "/nix";
                      mountOptions = ["compress=zstd" "noatime"];
                    };
                    "@srv" = {
                      mountpoint = "/srv";
                      mountOptions = ["compress=zstd" "noatime"];
                    };
                    "@swap" = {
                      mountpoint = "/.swapvol";
                      swap.swapfile.size = "16G";
                    };
                  };
                };
              };
            };
          };
        };
      };
    };
  };
}
