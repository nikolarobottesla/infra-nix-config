{ lib,
  outputs,
  pkgs,
  ... }:
{
  imports = [
    ./actualbudget.nix
    ./auto-update.nix
    ./btrbk-client.nix
    ./btrbk-server.nix
    ./cloudflare-ip-list.nix
    ./cockpit.nix
    ./create_ap.nix
    ./desktop-base.nix
    ./desktop-dev.nix
    ./dev.nix
    ./gaming.nix
    ./dns.nix
    ./forgejo.nix
    ./jellyfin.nix
    ./laptop.nix
    ./llm-server.nix
    ./nextcloud.nix
    ./nginx.nix
    ./nps.nix
    ./code-server.nix
    ./remote-install.nix
    ./secureboot.nix
    ./semi-active-av.nix
    ./snapper.nix
    ./tailscale-tls.nix
    ./user.nix
  ];
  nix.settings = {
      # Deduplicate and optimize nix store
    auto-optimise-store = true;
    # enable flakes
    experimental-features = [ "nix-command" "flakes" ];
  };

  nixpkgs.config.allowUnfree = lib.mkDefault true;
  nixpkgs.overlays = [
    outputs.overlays.unstable-packages
  ];

  # default packages
  environment.systemPackages = with pkgs; [
    gh # github cli
    git
    htop
    jq
    lshw
    ookla-speedtest
    pciutils
    sops
    ssh-to-age
    tree
    wget
  ];

  programs.tmux = {
    enable = true;
    extraConfig = "set -g allow-passthrough on";  # allow clipboard passthrough
  };

  security.pki.caCertificateBlacklist = [
    "Comodo AAA Services root"
  ];

  sops = {
    # This will add secrets.yml to the nix store
    # You can avoid this by adding a string to the full path instead, i.e.
    # sops.defaultSopsFile = "/root/.sops/secrets/example.yaml";
    defaultSopsFile = ./secrets.yaml;
    # This will automatically import SSH keys as age keys
    age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
    # This is using an age key that is expected to already be in the filesystem
    age.keyFile = "/var/lib/sops-nix/key.txt";
    # This will generate a new key if the key specified above does not exist
    age.generateKey = true;
    # This is the actual specification of the secrets.
    # secrets.sshpub_igor = {
    #   neededForUsers = true;
    # };
  };
  
  # default services

  # disable this service, it fails and thus nixos-rebuild switch takes longer
  # might be working now 1/17/25, code-server can start too quickly and fails its 5 tries before network is up
  # systemd.services.NetworkManager-wait-online.enable = lib.mkForce false;
  
  services.fwupd.enable = true;

  # Enable the OpenSSH daemon.
  services.openssh = {
    enable = true;
    # require public key authentication for better security
    settings.PasswordAuthentication = false;
    settings.KbdInteractiveAuthentication = false;
    #settings.PermitRootLogin = "yes";
  };

  services.tailscale.enable = lib.mkDefault true;
  services.tailscale.package = pkgs.unstable.tailscale;

  my.auto-update.enable = lib.mkDefault true;

  # Automatic Garbage Collection
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 7d";
  };
}
