# more complex example https://github.com/bestlem/nixos-configs/tree/main/hosts/x86_64-linux/meteion/samba
{
  config,
  lib,
  pkgs,
  ...
}:
with lib; let
  cfg = config.my.samba-server;

  smbUserNames = [ "igor" "media" "sauce" ];
  
  smbUsers = lib.genAttrs smbUserNames (name: {
    isSystemUser = true;
    description = "Samba user";
    group = "samba-users";
    shell = pkgs.shadow;
  });

in {
  options.my.samba-server = {
    enable = mkEnableOption "samba server";

    arrayMnt = mkOption {
      type = types.str;
      description = "storage array mount point";
      default = "/srv/array0";
    };

    userName = mkOption {
      type = types.str;
      description = "user name of share owner";
      default = "deer";
    };

    hostsAllow = mkOption {
      type = types.listOf types.str;
      description = "Networks allowed by Samba's hosts allow directive (from the host allowlist).";
    };

    # writeList = mkOption {
    #   type = types.list;
    #   description = "list of write access samba users";
    #   default = [];
    # };

    # passwdFile = mkOption {
    #   type = types.str;
    #   description = "smbpasswd formatted file for import";
    #   default = "";
    # };

  };

  config = mkIf cfg.enable {

    users.groups.samba-users = { };

    # add smb-rw group to rw users
    # users.users = smbUsers // {
    #   igor = smbUsers.igor // {
    #     extraGroups = [ "smb-rw" ];
    #   };
    # };
    # The container user must be able to delete/move files that igor drops
    # via SMB (e.g. calibre ingest): SMB creates them igor:samba-users 0775,
    # and without group membership deer only gets other r-x, so unlinking
    # fails with EACCES and CWA re-imports the same files on every refresh.
    users.users = smbUsers // {
      ${cfg.userName}.extraGroups = [ "samba-users" ];
    };

    sops.secrets.smb-passwd = {
      sopsFile = ./secrets.yaml;
      mode = "400";
    };

    # https://www.samba.org/samba/docs/current/man-html/pdbedit.8.html
    system.activationScripts = lib.mkIf config.services.samba.enable {
      sambaUserSetup = {
        text = ''
          ${pkgs.samba}/bin/pdbedit \
            -i smbpasswd:${config.sops.secrets.smb-passwd.path} \
            -e tdbsam:/var/lib/samba/private/passdb.tdb
          ${pkgs.tailscale}/bin/tailscale serve --bg --tcp 445 tcp://localhost:445
        '';
        deps = [ "setupSecrets" ];
      };
    };

    # https://www.freedesktop.org/software/systemd/man/tmpfiles.d
    systemd.tmpfiles.rules = [
      # "z /srv/array0 0750 deer users"
      # "Z ${cfg.arrayMnt}/media 0775 ${cfg.userName} samba-users"  # ran once in the beginning
      # Non-recursive on purpose: syncthing.nix's recursive Z rules for the
      # receive-only subfolders (sync, k-laptop, ...) must stay authoritative.
      # The setgid bit makes new entries inherit samba-users as their group.
      "z ${cfg.arrayMnt}/private 2775 ${cfg.userName} samba-users"
      # Calibre ingest drop folder (under the media share, where igor is in
      # the write list): group write for samba-users, setgid so files dropped
      # via SMB inherit the group. Non-recursive like the `private` rule.
      "z ${cfg.arrayMnt}/media/calibre/ingest 2775 ${cfg.userName} samba-users"
      # "Z ${cfg.arrayMnt}/private/duplicati 0755 igor samba-users"  # used to allow samba igor to write
    ];
      
    # https://gist.github.com/vy-let/a030c1079f09ecae4135aebf1e121ea6
    services.samba = {
      package = pkgs.samba4Full;
      # ^^ `samba4Full` is compiled with avahi, ldap, AD etc support (compared to the default package, `samba`
      # Required for samba to register mDNS records for auto discovery 
      # See https://github.com/NixOS/nixpkgs/blob/592047fc9e4f7b74a4dc85d1b9f5243dfe4899e3/pkgs/top-level/all-packages.nix#L27268
      enable = true;
      openFirewall = true;
      settings = {
        global = {
          browsable = "yes";
          workgroup = "WORKGROUP";
          security = "user";
          "server string" = config.networking.hostName;
          "netbios name" = config.networking.hostName;
          # "use sendfile" = "yes";
          "server min protocol" = "SMB3";
          # "server smb encrypt" = "required";
          # https://github.com/tailscale/tailscale/issues/6856#issuecomment-1485385748
          # these next 2 are for tailscale
          interfaces = "lo eno1";
          # "bind interfaces only" = "yes"; # doesn't seem to be an available option anymore 20241200
          # Loopback stays allowed so `tailscale serve --tcp 445` can reach smbd.
          "hosts allow" = lib.concatStringsSep " " (cfg.hostsAllow ++ [ "127.0.0.1" "localhost" ]);
          "hosts deny" = "0.0.0.0/0";
          "guest account" = "nobody";
          "map to guest" = "bad user";
          "read only" = "no";
          "guest ok" = "no";
          "create mask" = "0644";
          "directory mask" = "0755";
        };
        media = {
          path = "${cfg.arrayMnt}/media";
          "read only" = "yes";
          "write list" = "igor";
          # "guest ok" = "no";
          "create mask" = "0664";
          "directory mask" = "0775";
          # "force user" = "deer";
          # "force group" = "users";
        };
        # Dedicated drop share for calibre ingest. The container processes
        # run as host deer with NO supplementary groups (podman rootless
        # clears them), so they cannot unlink igor-owned files dropped via
        # the media share (CWA's post-ingest delete fails with EACCES and
        # files get re-imported). Force ownership to deer/samba-users here
        # so drops are deletable by the container after ingestion.
        ingest = {
          path = "${cfg.arrayMnt}/media/calibre/ingest";
          "valid users" = "igor";
          "read only" = "yes";
          "write list" = "igor";
          "force user" = cfg.userName;
          "force group" = "samba-users";
          "create mask" = "0664";
          "directory mask" = "0775";
        };
        private = {
          path = "${cfg.arrayMnt}/private";
          "valid users" = "igor sauce";
          # Share defaults to writable globally; make it read only here so
          # only users in write list (igor) can write. Otherwise sauce would
          # be writable too, despite being intended as read only.
          "read only" = "yes";
          "write list" = "igor";
          # "guest ok" = "no";
          "create mask" = "0644";
          "directory mask" = "0755";
          # Filesystem permissions grant samba-users write access; do not
          # force a user, otherwise igor loses write access to his own
          # duplicati folder (owned by igor:samba-users).
        };
      };
    };
    services.avahi = {
      settings.publish = {
        disable-publishing = false;
        disable-user-service-publishing = false;
        publish-addresses = true;
      };
      # ^^ Needed to allow samba to automatically register mDNS records (without the need for an `extraServiceFile`
      #nssmdns4 = true;
      # ^^ Not one hundred percent sure if this is needed- if it aint broke, don't fix it
      enable = true;
      openFirewall = true;
    };
    services.samba-wsdd = {
      enable = true;
      openFirewall = true;
    };

    networking.firewall.enable = lib.mkDefault true;

    environment.systemPackages = with pkgs; [
      cifs-utils  # needed for domain name resolution using cifs(samba)
    ];
  };
}