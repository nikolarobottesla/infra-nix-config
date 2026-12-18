{ config, lib, pkgs, ...  }:
with lib; let
  cfg = config.my.remote-install;
  userName = "nixos";
in {
  options.my.remote-install = {
    enable = mkEnableOption "remote install option";
    
    hostName = mkOption {
      type = types.str;
      description = "hostname";
      default = "fresh-nix";
    };
  };
  
  config =  mkIf cfg.enable {

    # don't know what this was disabled
    # console.enable = false;

    networking.hostName = "${ cfg.hostName }"; # Define your hostname.

    # so you can use sudo without password
    security.sudo.wheelNeedsPassword = false;

    # Run unpatched dynamic binaries on NixOS, e.g. vscode server
    programs.nix-ld.enable = true;

    # # enabled in default.nix
    # # Enable the OpenSSH daemon.
    # services.openssh = {
    #   enable = true;
    #   # require public key authentication for better security
    #   settings.PasswordAuthentication = false;
    #   settings.KbdInteractiveAuthentication = false;
    #   #settings.PermitRootLogin = "yes";
    # };
  };
}