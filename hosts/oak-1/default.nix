{ config, home-manager, inputs, lib, options, pkgs, ... }:
let
  hostName = "oak-1";
  userName = "deer";
  domain = "${hostName}.stork-galaxy.ts.net";
  # Host-local private values (public domain + Let's Encrypt email), untracked
  # in this repo. fetchurl copies the file into the store at evaluation time
  # with a pinned hash, keeping evaluation pure (no --impure). After editing
  # /etc/nixos/private.nix, update the hash with:
  #   nix hash file --sri /etc/nixos/private.nix
  externalFile = builtins.fetchurl {
    url = "file:///etc/nixos/private.nix";
    sha256 = "sha256-W9e89zKDBSop1wnbi9BgVrSMzsz2a1nuIR/0FBmuqb0=";
  };
  userMnt = "/home/${userName}/mnt";
  arrayMnt = "/srv/array0";
  serviceData = "${arrayMnt}/services";
  # Tailnet address of this host. Traefik reaches host-native services (nginx)
  # through it so the Tailscale certificate matches the requested name.
  tailnetIP = "100.92.38.20";
  # Private/LAN and Tailscale ranges allowed to reach tailnet-only services.
  # Single source of truth for Samba's host filter and Traefik's
  # lldap/calibre allowlist.
  tailnetAllowlist = [
    "10.0.0.0/8"
    "172.16.0.0/12"
    "192.168.0.0/16"
    "100.64.0.0/10"
    "fd7a:115c:a1e0::/48"
  ];
  nextcloudPublicDomain = "nextcloud.${config.my.nps.domain}";
  # script to update podman containers
  # TODO add service to run this periodically, move this and other podman stuff into a module
  update-containers = pkgs.writeShellScriptBin "update-containers" ''
    SUDO=""
    if [[ $(id -u) -ne 0 ]]; then
      SUDO="sudo"
    fi

      images=$($SUDO ${pkgs.podman}/bin/podman ps -a --format="{{.Image}}" | sort -u)

      for image in $images
      do
        $SUDO ${pkgs.podman}/bin/podman pull $image
      done

      $SUDO ${pkgs.podman}/bin/podman restart --all
  '';
in
{
  imports = [
    externalFile
    inputs.disko.nixosModules.disko
    ./disko-config.nix
    ./hardware-configuration.nix
    ./samba.nix
    ./syncthing.nix
  ];

  # Use the systemd-boot EFI boot loader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.supportedFilesystems = [ "ntfs" ];

  # enable clamav with services
  # semi-active-av.enable = true;

  networking.hostName = "${ hostName }"; # Define your hostname.
  networking.wireless.enable = lib.mkForce false;
  networking.networkmanager.enable = true;  # Easiest to use and most distros use this by default.

  # Set your time zone.
  time.timeZone = "America/Chicago";

  # Select internationalisation properties.
  i18n.defaultLocale = "en_US.UTF-8";
  console = {
    # font = "Lat2-Terminus16";
    keyMap = "us";
  };

  # sops.secrets = {
  #   smb-secrets = {
  #     sopsFile = ./secrets.yaml;
  #   };
  # };

  # for mounting previous server share
  # fileSystems."${userSrv}/<server host name>/media" = {
  #   device = "//<server host name>/media";
  #   fsType = "cifs";
  #   options = let
  #     # this line prevents hanging on network split
  #     automount_opts = "x-systemd.automount,noauto,x-systemd.idle-timeout=60,x-systemd.device-timeout=5s,x-systemd.mount-timeout=5s";

  #   in ["${automount_opts},credentials=${config.sops.secrets.smb-secrets.path}"];
  # };
  
  # https://www.freedesktop.org/software/systemd/man/tmpfiles.d
  systemd.tmpfiles.rules = [
    # "z /srv/array0 0750 deer users"
    # one of these is needed for nextcloud
    "z ${arrayMnt} 0755 root root"
    "z ${serviceData} 0755 root root"
  ];

  my.dev.enable = true;
  my.dev.userName = userName;

  my.user.userName = userName;

  sops.secrets = {
    code-server-hashed-pass = {
      sopsFile = ./secrets.yaml;
      owner = userName;
      group = "users";
      mode = "0400";
    };

    # NPS / Nix Podman Stacks
    "traefik/cf_api_token" = {
      sopsFile = ./secrets.yaml;
      owner = userName;
      group = "users";
      mode = "0400";
    };
    "authelia/jwt_secret" = {
      sopsFile = ./secrets.yaml;
      owner = userName;
      group = "users";
      mode = "0400";
    };
    "authelia/session_secret" = {
      sopsFile = ./secrets.yaml;
      owner = userName;
      group = "users";
      mode = "0400";
    };
    "authelia/encryption_key" = {
      sopsFile = ./secrets.yaml;
      owner = userName;
      group = "users";
      mode = "0400";
    };
    "authelia/smtp_user" = {
      sopsFile = ./secrets.yaml;
      owner = userName;
      group = "users";
      mode = "0400";
    };
    "authelia/smtp_app_password" = {
      sopsFile = ./secrets.yaml;
      owner = userName;
      group = "users";
      mode = "0400";
    };
    "authelia/oidc_hmac_secret" = {
      sopsFile = ./secrets.yaml;
      owner = userName;
      group = "users";
      mode = "0400";
    };
    "authelia/oidc_rsa_pk" = {
      sopsFile = ./secrets.yaml;
      owner = userName;
      group = "users";
      mode = "0400";
    };
    "lldap/admin_password" = {
      sopsFile = ./secrets.yaml;
      owner = userName;
      group = "users";
      mode = "0400";
    };
    "lldap/jwt_secret" = {
      sopsFile = ./secrets.yaml;
      owner = userName;
      group = "users";
      mode = "0400";
    };
    "lldap/key_seed" = {
      sopsFile = ./secrets.yaml;
      owner = userName;
      group = "users";
      mode = "0400";
    };
    "homepage/auth_secret" = {
      sopsFile = ./secrets.yaml;
      owner = userName;
      group = "users";
      mode = "0400";
    };
    "homepage/oidc_client_secret" = {
      sopsFile = ./secrets.yaml;
      owner = userName;
      group = "users";
      mode = "0400";
    };
    "paperless/oidc_client_secret" = {
      sopsFile = ./secrets.yaml;
      owner = userName;
      group = "users";
      mode = "0400";
    };
    "paperless/secret_key" = {
      sopsFile = ./secrets.yaml;
      owner = userName;
      group = "users";
      mode = "0400";
    };
    "paperless/db_password" = {
      sopsFile = ./secrets.yaml;
      owner = userName;
      group = "users";
      mode = "0400";
    };
    "paperless/admin_password" = {
      sopsFile = ./secrets.yaml;
      owner = userName;
      group = "users";
      mode = "0400";
    };
    "monitoring/grafana_oidc_client_secret" = {
      sopsFile = ./secrets.yaml;
      owner = userName;
      group = "users";
      mode = "0400";
    };
    "pinepods/admin_pass" = {
      sopsFile = ./secrets.yaml;
      owner = userName;
      group = "users";
      mode = "0400";
    };
    "pinepods/db_pass" = {
      sopsFile = ./secrets.yaml;
      owner = userName;
      group = "users";
      mode = "0400";
    };
    "pinepods/oidc_client_secret" = {
      sopsFile = ./secrets.yaml;
      owner = userName;
      group = "users";
      mode = "0400";
    };
    "calibre/oidc_client_secret" = {
      sopsFile = ./secrets.yaml;
      owner = userName;
      group = "users";
      mode = "0400";
    };
    # Forgejo OIDC client secret, one value with two readers: NPS hashes it
    # into Authelia's config (rootless stack, runs as deer) and the native
    # forgejo service reads it in preStart (`admin auth` sync). Hence owner
    # forgejo + group users (deer's primary group) mode 0440 instead of the
    # usual owner-only 0400. See my.forgejo below / modules/nixos/forgejo.nix.
    "forgejo/oidc_client_secret" = {
      sopsFile = ./secrets.yaml;
      owner = "forgejo";
      group = "users";
      mode = "0440";
    };
    # Forgejo bootstrap admin (local break-glass) password, read only by the
    # forgejo preStart. Created once; rotate with
    # `forgejo admin user change-password`.
    "forgejo/admin_password" = {
      sopsFile = ./secrets.yaml;
      owner = "forgejo";
      group = "forgejo";
      mode = "0400";
    };
    "nps/restic_backup_password" = {
      sopsFile = ./secrets.yaml;
      owner = userName;
      group = "users";
      mode = "0400";
    };
    "cloudflared-tunnel-token" = {
      sopsFile = ./secrets.yaml;
      owner = "root";
      group = "root";
      mode = "0400";
    };
    # Cloudflare IP list sync (read by systemd LoadCredential as root).
    "cloudflare/ip-list-urls" = {
      sopsFile = ./secrets.yaml;
      owner = "root";
      group = "root";
      mode = "0400";
    };
    "cloudflare/account-id" = {
      sopsFile = ./secrets.yaml;
      owner = "root";
      group = "root";
      mode = "0400";
    };
    "cloudflare/ip-list-id" = {
      sopsFile = ./secrets.yaml;
      owner = "root";
      group = "root";
      mode = "0400";
    };
    "cloudflare/api-token" = {
      sopsFile = ./secrets.yaml;
      owner = "root";
      group = "root";
      mode = "0400";
    };
  };

  my.nps = {
    enable = true;
    tailnetAllowlist = tailnetAllowlist;
    hostIP4Address = "127.0.0.1";
    cloudflared = {
      enable = true;
      tokenFile = config.sops.secrets."cloudflared-tunnel-token".path;
    };
    # Nextcloud stays a host-native NixOS service behind the host nginx; expose
    # it publicly as nextcloud.<baseDomain> through Traefik's file provider.
    hostServices.nextcloud = {
      host = nextcloudPublicDomain;
      upstream = "https://${tailnetIP}";
      tlsServerName = domain;
    };
    secrets.traefik.cfDnsApiToken = config.sops.secrets."traefik/cf_api_token".path;
    secrets.authelia.jwtSecret = config.sops.secrets."authelia/jwt_secret".path;
    secrets.authelia.sessionSecret = config.sops.secrets."authelia/session_secret".path;
    secrets.authelia.storageEncryptionKey = config.sops.secrets."authelia/encryption_key".path;
    secrets.authelia.smtpUser = config.sops.secrets."authelia/smtp_user".path;
    secrets.authelia.smtpPassword = config.sops.secrets."authelia/smtp_app_password".path;
    secrets.authelia.oidc.hmacSecret = config.sops.secrets."authelia/oidc_hmac_secret".path;
    secrets.authelia.oidc.jwksRsaKey = config.sops.secrets."authelia/oidc_rsa_pk".path;
    secrets.lldap.adminPassword = config.sops.secrets."lldap/admin_password".path;
    secrets.lldap.jwtSecret = config.sops.secrets."lldap/jwt_secret".path;
    secrets.lldap.keySeed = config.sops.secrets."lldap/key_seed".path;
    secrets.homepage.authSecret = config.sops.secrets."homepage/auth_secret".path;
    secrets.homepage.oidcClientSecret = config.sops.secrets."homepage/oidc_client_secret".path;
    secrets.paperless.oidcClientSecret = config.sops.secrets."paperless/oidc_client_secret".path;
    secrets.paperless.secretKey = config.sops.secrets."paperless/secret_key".path;
    secrets.paperless.dbPassword = config.sops.secrets."paperless/db_password".path;
    secrets.paperless.adminPassword = config.sops.secrets."paperless/admin_password".path;
    secrets.monitoring.grafanaOidcClientSecret = config.sops.secrets."monitoring/grafana_oidc_client_secret".path;
    secrets.pinepods.adminPassword = config.sops.secrets."pinepods/admin_pass".path;
    secrets.pinepods.dbPassword = config.sops.secrets."pinepods/db_pass".path;
    secrets.pinepods.oidcClientSecret = config.sops.secrets."pinepods/oidc_client_secret".path;
    secrets.calibre.oidcClientSecret = config.sops.secrets."calibre/oidc_client_secret".path;
    secrets.forgejo.oidcClientSecret = config.sops.secrets."forgejo/oidc_client_secret".path;
    secrets.restic.passwordFile = config.sops.secrets."nps/restic_backup_password".path;
  };

  # Replace the Cloudflare IP list with the union of IPs published by the
  # configured sources (HTTP URLs or DNS names). The list is the allowlist used
  # by the Nextcloud Cloudflare WAF rule.
  my.cloudflareIpList = {
    enable = true;
    sourcesFile = config.sops.secrets."cloudflare/ip-list-urls".path;
    accountIdFile = config.sops.secrets."cloudflare/account-id".path;
    listIdFile = config.sops.secrets."cloudflare/ip-list-id".path;
    tokenFile = config.sops.secrets."cloudflare/api-token".path;
  };

  home-manager.users."${userName}" = lib.mkMerge [
    (import ../../home-manager/home.nix)
    {
      # The state version is required and should stay at the version you
      # originally installed.
      home.stateVersion = "23.11";
    }
  ];
  
  # List packages installed in system profile. To search, run:
  # $ nix search wget
  environment.systemPackages = with pkgs; [
    e2fsprogs
    hddtemp
    iotop
    podman-compose
    podman-tui
    smartmontools
    update-containers
  ];

  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.

  programs.gnupg.agent = {
    enable = true;
    enableSSHSupport = true;
  };

  # List services that you want to enable:
  services.btrfs.autoScrub = {
    enable = true;
    interval = "monthly";
    fileSystems = [ "/srv" ];  # only scrub here
  };

  my.actualbudget = {
    enable = true;
    dataDir = "${serviceData}/actualbudget";
    domain = domain;
    sslCertificate = "${config.my.tailscale-tls.certDir}/cert.crt";
    sslCertificateKey = "${config.my.tailscale-tls.certDir}/key.key";
  };

  # my.auto-update.enable = lib.mkForce false;

  my.btrbk-client.enable = true;

  my.jellyfin.enable = true;


  my.nextcloud = {
    enable = true;
    domain = domain;
    publicDomain = nextcloudPublicDomain;
    trustedProxies = [tailnetIP];
  };
  # allow nextcloud to read syncthing files
  users.users.nextcloud.extraGroups = [ config.services.syncthing.group ];

  # Forgejo: tailnet-only. forgejo.<domain>'s DNS A record points at the
  # tailnet IP (DNS-only, like lldap/calibre above); host nginx terminates
  # the LE wildcard certificate on *:443 and proxies to the loopback-only
  # service (see the forgejo-tailnet vhost in modules/nixos/forgejo.nix).
  # OIDC via Authelia: the client is registered in my.nps (nps.nix) and the
  # Forgejo auth source is synced declaratively by the module's preStart
  # from the same sops secret. Data lives in serviceData.
  my.forgejo = {
    enable = true;
    domain = "forgejo.${config.my.nps.domain}";
    dataDir = "${serviceData}/forgejo";
    sslCertificate = "/var/lib/nginx/wildcard/fullchain.pem";
    sslCertificateKey = "/var/lib/nginx/wildcard/key.pem";
    admin = {
      passwordFile = config.sops.secrets."forgejo/admin_password".path;
    };
    oidc = {
      enable = true;
      discoveryUrl = "https://authelia.${config.my.nps.domain}/.well-known/openid-configuration";
      clientSecretFile = config.sops.secrets."forgejo/oidc_client_secret".path;
      # Only LLDAP users in this group (via Authelia's groups claim) may log
      # in to Forgejo via OIDC. The group must exist in LLDAP with the user
      # as a member, or OIDC login is refused (local admin login still works).
      allowedGroup = "forgejo_user";
    };
    # Daily discovery: mirror nikolarobottesla's public GitHub repos into the
    # github-mirrors org as Forgejo pull mirrors (no GitHub auth needed).
    # The sync runs as deer using deer's fj login; see
    # modules/nixos/forgejo.nix (githubMirrors).
    githubMirrors = {
      enable = true;
      sourceOwner = "nikolarobottesla";
      targetOrg = "github-mirrors";
      user = userName;
      # Mirror forks too, but skip large ones (>10 MiB by GitHub-reported size).
      includeForks = true;
      forkMaxSizeKB = 10240;
    };
  };
  
  my.nginx = {
    enable = true;
    domain = domain;
  };
  # lldap UI is tailnet-only, reached as https://lldap.<domain>: the name's
  # DNS A record points at the tailnet IP (DNS-only record in Cloudflare), so
  # browsers land here directly. Host nginx terminates TLS (Traefik's LE
  # wildcard cert, extracted by traefik-wildcard-cert below) sharing the
  # *:443 socket with the tailnet-name vhost via SNI, and proxies into
  # Traefik (loopback socket) where the `ipwhitelist-tailnet` middleware
  # (RFC1918 + Tailscale CGNAT) rejects any non-LAN/tailnet source. Public
  # clients therefore never reach lldap.
  services.nginx.virtualHosts."lldap-tailnet" = {
    serverName = "lldap.${config.my.nps.domain}";
    addSSL = true;
    listen = [
      {
        addr = "*";
        port = 443;
        ssl = true;
      }
      {
        addr = "[::0]";
        port = 443;
        ssl = true;
      }
    ];
    sslCertificate = "/var/lib/nginx/wildcard/fullchain.pem";
    sslCertificateKey = "/var/lib/nginx/wildcard/key.pem";
    locations."/" = {
      proxyPass = "https://127.0.0.1:8443";
      extraConfig = ''
        proxy_set_header Host lldap.${config.my.nps.domain};
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_ssl_verify off;
        proxy_ssl_server_name on;
        proxy_ssl_name lldap.${config.my.nps.domain};
      '';
    };
  };
  # calibre (Calibre-Web-Automated) is tailnet-only the same way, reached as
  # https://calibre.<domain> (DNS A record -> tailnet IP, DNS-only). Host
  # nginx terminates TLS (LE wildcard, see above) and proxies into Traefik,
  # which routes it and applies the `ipwhitelist-tailnet` middleware. This
  # name is also the Authelia OIDC redirect URI / CWA OAuth Redirect Host
  # configured in nps.nix.
  services.nginx.virtualHosts."calibre-tailnet" = {
    serverName = "calibre.${config.my.nps.domain}";
    addSSL = true;
    listen = [
      {
        addr = "*";
        port = 443;
        ssl = true;
      }
      {
        addr = "[::0]";
        port = 443;
        ssl = true;
      }
    ];
    sslCertificate = "/var/lib/nginx/wildcard/fullchain.pem";
    sslCertificateKey = "/var/lib/nginx/wildcard/key.pem";
    locations."/" = {
      proxyPass = "https://127.0.0.1:8443";
      extraConfig = ''
        proxy_set_header Host calibre.${config.my.nps.domain};
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_ssl_verify off;
        proxy_ssl_server_name on;
        proxy_ssl_name calibre.${config.my.nps.domain};
      '';
    };
  };
  # Extract Traefik's Let's Encrypt wildcard certificate (*.<domain>, stored
  # base64-encoded in its acme.json) for the host nginx vhosts above, which
  # share the *:443 socket with the tailnet-name vhost via SNI. Traefik owns
  # issuance/renewal (Cloudflare DNS challenge); this only copies the cert
  # out and reloads nginx when it changes. Runs at boot (ordered before
  # nginx via the Wants=/After= below) and daily via the timer.
  systemd.services.traefik-wildcard-cert = {
    description = "Extract Traefik LE wildcard certificate for host nginx";
    wantedBy = [ "multi-user.target" ];
    serviceConfig.Type = "oneshot";
    script = ''
      set -euo pipefail
      ACME_FILE="${config.my.nps.storageBaseDir}/traefik/letsencrypt/acme.json"
      OUT_DIR="/var/lib/nginx/wildcard"
      WILDCARD="*.${config.my.nps.domain}"
      # nginx runs (and config-tests) as the `nginx` user, which is a member
      # of the tailscale-tls group — mirror that group's 0640 pattern so the
      # cert/key stay unreadable to others but readable to nginx.
      CERT_GROUP="${config.users.groups.tailscale-tls.name}"
      ${pkgs.coreutils}/bin/install -d -g "$CERT_GROUP" -m 0750 "$OUT_DIR"
      EXTRACT() {
        ${pkgs.jq}/bin/jq -r --arg name "$WILDCARD" --arg field "$1" '
          [.[] | .Certificates[]?
           | select(.domain.main == $name
                    or (((.domain.sans // []) | index($name)) != null))]
          | .[0][$field] // empty' "$ACME_FILE"
      }
      CERT_B64=$(EXTRACT certificate)
      KEY_B64=$(EXTRACT key)
      if [ -z "$CERT_B64" ] || [ -z "$KEY_B64" ]; then
        echo "wildcard certificate for $WILDCARD not found in $ACME_FILE" >&2
        exit 1
      fi
      TMP_DIR=$(${pkgs.coreutils}/bin/mktemp -d "$OUT_DIR/.extract.XXXXXX")
      trap '${pkgs.coreutils}/bin/rm -rf "$TMP_DIR"' EXIT
      printf '%s' "$CERT_B64" | ${pkgs.coreutils}/bin/base64 -d > "$TMP_DIR/fullchain.pem"
      printf '%s' "$KEY_B64" | ${pkgs.coreutils}/bin/base64 -d > "$TMP_DIR/key.pem"
      CHANGED=0
      ${pkgs.diffutils}/bin/cmp -s "$TMP_DIR/fullchain.pem" "$OUT_DIR/fullchain.pem" || CHANGED=1
      ${pkgs.diffutils}/bin/cmp -s "$TMP_DIR/key.pem" "$OUT_DIR/key.pem" || CHANGED=1
      # Install unconditionally so group/mode are repaired even when the
      # cert content itself is unchanged; reload nginx only on real change.
      ${pkgs.coreutils}/bin/install -g "$CERT_GROUP" -m 0640 "$TMP_DIR/fullchain.pem" "$OUT_DIR/fullchain.pem"
      ${pkgs.coreutils}/bin/install -g "$CERT_GROUP" -m 0640 "$TMP_DIR/key.pem" "$OUT_DIR/key.pem"
      if [ "$CHANGED" = 1 ] && systemctl is-active --quiet nginx.service; then
        systemctl reload nginx.service
      fi
    '';
  };
  systemd.timers.traefik-wildcard-cert = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "daily";
      RandomizedDelaySec = "2h";
      Persistent = true;
    };
  };
  systemd.services.nginx.after = [ "tailscaled.service" "traefik-wildcard-cert.service" ];
  systemd.services.nginx.wants = [ "traefik-wildcard-cert.service" ];

  my.cockpit = {
    enable = true;
    domain = domain;
  };

  my.code-server = {
    enable = true;
    userName = userName;
    host = domain;
    hashedPasswordFile = config.sops.secrets.code-server-hashed-pass.path;
  };
  
  # samba
  my.samba-server = {
    enable = true;
    userName = userName;
    hostsAllow = tailnetAllowlist;
  };

  sops.secrets = {
    syncthing-cert = {
      sopsFile = ./secrets.yaml;
      mode = "0400";
      owner = "syncthing";
      group = "syncthing";
    };
    syncthing-key = {
      sopsFile = ./secrets.yaml;
      mode = "0400";
      owner = "syncthing";
      group = "syncthing";
    };
  };
  my.syncthing = {
    enable = true;
    cert = config.sops.secrets.syncthing-cert.path;
    key = config.sops.secrets.syncthing-key.path;
  };

  services.tailscale.useRoutingFeatures = "server";

  # Open ports in the firewall.
  # networking.firewall.allowedTCPPorts = [ ... ];
  # networking.firewall.allowedUDPPorts = [ ... ];
  # Or disable the firewall altogether.
  # networking.firewall.enable = false;

  virtualisation = {
    oci-containers.backend = "podman";
    podman = {
      enable = true;

      # Create a `docker` alias for podman, to use it as a drop-in replacement
      dockerCompat = true;

      # Required for containers under podman-compose to be able to talk to each other.
      defaultNetwork.settings.dns_enabled = true;

      # remove unused images 
      autoPrune = {
        enable = true;
        flags = [ "--all" ];
      };
    };
  };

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
