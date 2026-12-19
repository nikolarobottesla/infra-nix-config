{
  description = "nikolarobottesla NixOS flake";
  nixConfig.extra-experimental-features = "pipe-operators";
  inputs = {
    bc250.url = "github:nikolarobottesla/bc250-nixos";
    # bc250.url = "path:/home/igor/code/bc250-nixos/"; # example of local path
    bc250.inputs.nixpkgs.follows = "nixpkgs";
    disko.url = "github:nix-community/disko";
    disko.inputs.nixpkgs.follows = "nixpkgs";
    home-manager.url = "github:nix-community/home-manager/release-26.11";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
    # Declarative tap management
    homebrew-core.url = "github:homebrew/homebrew-core";
    homebrew-core.flake = false;
    homebrew-cask.url = "github:homebrew/homebrew-cask";
    homebrew-cask.flake = false;
    # hermes-agent.url = "github:NousResearch/hermes-agent";
    # hermes-agent.inputs.nixpkgs.follows = "nixpkgs-unstable";
    lanzaboote.url = "github:nix-community/lanzaboote/v1.2.0";
    lanzaboote.inputs.nixpkgs.follows = "nixpkgs-unstable";
    nixos-hardware.url = "github:nikolarobottesla/nixos-hardware/master";
    nixos-apple-silicon.url = "github:nix-community/nixos-apple-silicon";
    nixos-apple-silicon.inputs.nixpkgs.follows = "nixpkgs";
    nixos-wsl.url = "github:nix-community/NixOS-WSL";
    nixos-wsl.inputs.nixpkgs.follows = "nixpkgs";
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";
    # nixpkgs-master.url = "github:nixos/nixpkgs/master";
    nix-darwin.url = "github:LnL7/nix-darwin/nix-darwin-26.11";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";
    nix-flatpak.url = "github:gmodena/nix-flatpak/?ref=latest";
    nix-gaming.url = "github:fufexan/nix-gaming";
    nix-gaming.inputs.nixpkgs.follows = "nixpkgs";
    nix-homebrew.url = "github:zhaofengli-wip/nix-homebrew";
    nix-podman-stacks.url = "github:Tarow/nix-podman-stacks/v0.21.0";
    nix-podman-stacks.inputs.nixpkgs.follows = "nixpkgs";
    nix-podman-stacks.inputs.home-manager.follows = "home-manager";
    sops-nix.url = "github:Mic92/sops-nix";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";
    # vscode-server.url = "github:nix-community/nixos-vscode-server";
  };
  outputs = {
    self,
    bc250,
    disko,
    home-manager,
    homebrew-core,
    homebrew-cask,
    # hermes-agent,
    lanzaboote,
    nixos-hardware,
    nixos-apple-silicon,
    nixos-wsl,
    nixpkgs,
    nixpkgs-unstable,
    # nixpkgs-master,
    nix-darwin,
    nix-flatpak,
    nix-gaming,
    nix-homebrew,
    sops-nix,
    # vscode-server,
    ...
  } @ inputs: let
    inherit (self) outputs;
    # Supported systems for your flake packages, shell, etc.
    systems = [
      "aarch64-linux"
      "i686-linux"
      "x86_64-linux"
      "aarch64-darwin"
      "x86_64-darwin"
    ];
    # This is a function that generates an attribute by calling a function you
    # pass to it, with each system as an argument
    forAllSystems = nixpkgs.lib.genAttrs systems;
    defaultModules = [
      bc250.nixosModules.bc250
      # hermes-agent.nixosModules.default
      home-manager.nixosModules.default
      nix-flatpak.nixosModules.nix-flatpak
      nix-gaming.nixosModules.platformOptimizations
      sops-nix.nixosModules.sops
      ./modules/nixos
      ./modules/home-manager
    ];
    defaultModulesDarwin = [
      home-manager.darwinModules.home-manager
      nix-homebrew.darwinModules.nix-homebrew
      ./modules/home-manager
    ];
  in rec {
    # Your custom packages
    # Accessible through 'nix build', 'nix shell', etc
    # packages = forAllSystems (system: import ./pkgs nixpkgs.legacyPackages.${nixpkgs.hostPlatform.system});
    # Formatter for your nix files, available through 'nix fmt'
    # Other options beside 'alejandra' include 'nixpkgs-fmt'
    formatter = forAllSystems (system: nixpkgs.legacyPackages.${nixpkgs.hostPlatform.system}.alejandra);

    # Your custom packages and modifications, exported as overlays
    overlays = import ./overlays {inherit inputs;};

    # Reusable home-manager modules you might want to export
    # These are usually stuff you would upstream into home-manager
    # homeManagerModules = import ./modules/home-manager;

    darwinConfigurations = let
      specialArgs = {inherit inputs outputs defaultModulesDarwin;};
    in {
      "3MJXFXK523D2" = nix-darwin.lib.darwinSystem {
        inherit specialArgs;
        modules = 
          defaultModulesDarwin ++ [
            ./hosts/mcfruit1
          ];
      };
      "cinnamon-ice" = nix-darwin.lib.darwinSystem {
        inherit specialArgs;
        modules =
          defaultModulesDarwin ++ [
            ./hosts/cinnamon-ice
          ];
      };
    };
    nixosConfigurations = let
      specialArgs = {inherit inputs outputs defaultModules;};
    in {
      "15TH-TURTLE" = nixpkgs.lib.nixosSystem {
        inherit specialArgs;
        modules =
          defaultModules
          ++ [
            ./hosts/15TH-TURTLE
          ];
      };
      bw-bc250 = nixpkgs.lib.nixosSystem {
        inherit specialArgs;
        modules =
          defaultModules
          ++ [
            ./hosts/bw-bc250
          ];
      };
      gp-bc250 = nixpkgs.lib.nixosSystem {
        inherit specialArgs;
        modules =
          defaultModules
          ++ [
            ./hosts/gp-bc250
          ];
      };
      # coconuts: set user password before applying
      coconut-2 = nixpkgs.lib.nixosSystem {
        inherit specialArgs;
        modules =
          defaultModules
          ++ [
            (import ./hosts/coconut {hostName = "coconut-2";})
            {
              time.timeZone = "America/Chicago";
              services.tailscale.useRoutingFeatures = "client";
            }
          ];
      };
      dark-desk = nixpkgs.lib.nixosSystem {
        inherit specialArgs;
        modules =
          defaultModules
          ++ [
            ./hosts/dark-desk
          ];
      };
      # wsl
      nixos = nixpkgs.lib.nixosSystem {
        inherit specialArgs;
        modules =
          defaultModules
          ++ [
            ./hosts/nixos
          ];
      };
      oakImage = nixpkgs.lib.nixosSystem {
        inherit specialArgs;
        modules =
          defaultModules
          ++ [
            "${nixpkgs}/nixos/modules/installer/cd-dvd/installation-cd-minimal.nix"
            disko.nixosModules.disko
            {
              nixpkgs.hostPlatform.system = "x86_64-linux";
              nixpkgs.buildPlatform.system = "x86_64-linux";
              my.remote-install = {
                enable = true;
                hostName = "oak";
              };
            }
          ];
      };
      oak-1 = nixpkgs.lib.nixosSystem {
        inherit specialArgs;
        modules =
          defaultModules
          ++ [
            ./hosts/oak-1
          ];
      };
      oak-2 = nixpkgs.lib.nixosSystem {
        inherit specialArgs;
        modules =
          defaultModules
          ++ [
            ./hosts/oak-2
          ];
      };
      oak-3 = nixpkgs.lib.nixosSystem {
        inherit specialArgs;
        modules =
          defaultModules
          ++ [
            ./hosts/oak-3
          ];
      };
      "pedro" = nixpkgs.lib.nixosSystem {
        inherit specialArgs;
        modules =
          defaultModules
          ++ [
            ./hosts/pedro
          ];
      };
      rpi4Image = nixpkgs.lib.nixosSystem {
        inherit specialArgs;
        modules =
          defaultModules
          ++ [
            "${nixpkgs}/nixos/modules/installer/sd-card/sd-image-aarch64.nix"
            nixos-hardware.nixosModules.raspberry-pi-4
            ./modules/nixos/pi4.nix
            {
              nixpkgs.config.allowUnsupportedSystem = true;
              nixpkgs.hostPlatform.system = "aarch64-linux";
              nixpkgs.buildPlatform.system = "x86_64-linux"; #If you build on x86 other wise changes this.
              # ... extra configs

              my.pi4.enable = true;
              my.remote-install = {
                enable = true;
                hostName = "coconut-3"; # change before build
              };

              nixpkgs.overlays = [
                (final: super: {
                  makeModulesClosure = x:
                    super.makeModulesClosure (x // {allowMissing = true;});
                })
              ];
            }
          ];
      };
      shialt = nixpkgs.lib.nixosSystem {
        inherit specialArgs;
        modules =
          defaultModules
          ++ [
            ./hosts/shialt
          ];
      };
      armadillo = nixpkgs.lib.nixosSystem {
        inherit specialArgs;
        modules =
          defaultModules
          ++ [
            inputs.nixos-apple-silicon.nixosModules.apple-silicon-support
            ./hosts/armadillo
          ];
      };
    };
    image.rpi4 = nixosConfigurations.rpi4Image.config.system.build.sdImage;
    image.oak = nixosConfigurations.oakImage.config.system.build.isoImage;
  };
}
