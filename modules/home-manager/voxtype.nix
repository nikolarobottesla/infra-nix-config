# modules/voxtype.nix
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.voxtype;
  voxtypePkg = pkgs.voxtype-onnx;
in {
  options.my.voxtype = {
    enable = lib.mkEnableOption "Voxtype streaming voice-to-text";

    userName = lib.mkOption {
      type = lib.types.str;
      default = "nixos";
      description = "User account to configure Voxtype for.";
    };
  };

  config = lib.mkIf cfg.enable {
    # 1. System-level permissions for dotool (uinput) and evdev hotkey (input)
    hardware.uinput.enable = true;
    users.users.${cfg.userName}.extraGroups = [ "input" "uinput" ];

    # 2. User-level Home Manager & Plasma Manager configuration
    home-manager.users.${cfg.userName} = {
      # imports = [ inputs.plasma-manager.homeModules.plasma-manager ];

      home.packages = with pkgs; [
        dotool
        wl-clipboard
      ];

      services.voxtype = {
        enable = true;
        package = voxtypePkg;
        environment.DOTOOL_PIPE = "%t/dotool-pipe";

        settings = {
          engine = "parakeet";
          state_file = "auto";
          parakeet = {
            model = "parakeet-unified-en-0.6b";
            streaming = true;
            streaming_chunk_secs = 0.56;
            streaming_left_context_secs = 5.6;
            streaming_right_context_secs = 0.56;
          };
          hotkey = {
            enabled = true;
            key = "SCROLLLOCK";
            mode = "toggle";
          };
          output = {
            mode = "type";
            driver_order = [ "dotool" "clipboard" ];
          };
        };
      };

      # Persistent uinput keyboard daemon to eliminate ~700ms per-chunk lag
      systemd.user.services.dotoold = {
        Unit.Description = "dotool daemon";
        Service = {
          Environment = [ "DOTOOL_PIPE=%t/dotool-pipe" ];
          ExecStartPre = "${pkgs.coreutils}/bin/rm -f %t/dotool-pipe";
          ExecStart = "${pkgs.dotool}/bin/dotoold";
          Restart = "on-failure";
        };
        Install.WantedBy = [ "graphical-session.target" ];
      };

      # KDE Plasma shortcut for toggle dictation
      # programs.plasma = {
      #   enable = true;
      #   hotkeys.commands."voxtype-toggle" = {
      #     name = "Voxtype Toggle Dictation";
      #     key = "Meta+Shift+V";
      #     command = "${voxtypePkg}/bin/voxtype record toggle";
      #   };
      # };
    };
  };
}
