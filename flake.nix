{
  description = "My nix config";

  inputs = {
    # Use the stable Nixpkgs collection by default and unstable for selected packages.
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";

    # Home Manager configures each user's applications and settings. Use the
    # release that matches NixOS and give it the same stable package collection.
    home-manager.url = "github:nix-community/home-manager/release-26.11";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";

    # Manage Flatpak applications from the user's Home Manager configuration.
    nix-flatpak.url = "github:gmodena/nix-flatpak/?ref=latest";

    # This tool lets us pick which dependencies to update from a list.
    # Our fork uses a version of Snowfall Lib compatible with Nixpkgs 26.11.
    snowfall-flake = {
      url = "github:OlaoluwaM/snowfall-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sysc-greet = {
      url = "github:OlaoluwaM/sysc-greet/custom-fork";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    claude-code.url = "github:sadjow/claude-code-nix";
    codex-cli.url = "github:sadjow/codex-cli-nix";
    omp.url = "github:can1357/oh-my-pi/v18.15.0";
    omp-claude-bridge.url = "github:OlaoluwaM/omp-claude-bridge/custom-branch";
    omp-claude-bridge.flake = false;
    pi-automode.url = "github:OlaoluwaM/pi-automode/custom-branch";
    pi-automode.flake = false;
    nixos-hardware.url = "github:NixOS/nixos-hardware/master";
    catppuccin.url = "github:catppuccin/nix/release-26.11";

    # Get Vicinae directly from its developers. Keep their version of Nixpkgs
    # so we can download their prebuilt package.
    vicinae.url = "github:vicinaehq/vicinae";
    vicinae-extensions = {
      url = "github:vicinaehq/extensions";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Galene uses Quickshell to display the desktop interface in Hyprland.
    # Match Galene's Quickshell revision so it can read workspace IDs and
    # detect when the screen unlocks.
    quickshell = {
      url = "git+https://git.outfoxxed.me/quickshell/quickshell?rev=18c95fae4aec2f9da465c5f42d7ae13fe65f2aba";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Download Galene's source. The Hyprland configuration packages it locally.
    galene.url = "github:OlaoluwaM/galene/main";
    galene.flake = false;
  };

  outputs =
    {
      self,
      nixpkgs,
      nixpkgs-unstable,
      claude-code,
      codex-cli,
      nixos-hardware,
      home-manager,
      nix-flatpak,
      catppuccin,
      sysc-greet,
      ...
    }@inputs:

    let
      hosts = {
        # boreas is a personal laptop. NixOS uses the username below to create
        # the account, and Home Manager reads its settings from home/<username>/default.nix.
        boreas = rec {
          system = "x86_64-linux";
          username = "olaolu";
          userFullName = "Olaoluwa Mustapha";
          nixosConfigPath = "/home/${username}/nixos-config";
          # Choose "gnome" or "hyprland" for the desktop. "none" skips the graphical desktop.
          desktopProfile = "hyprland";
          dotfilesRelativePath = "dotfiles/boreas/nixos";
          devDirname = "dev";
        };
      };

      boreas = hosts.boreas;

      # NixOS and Home Manager use the same unstable packages.
      unstable = import nixpkgs-unstable {
        system = boreas.system;
        config = {
          allowUnfree = true;
        };
      };

      # Make the laptop settings and package sources available to the files
      # that configure the user's home.
      homeSpecialArgs = {
        inherit inputs unstable;
        hostConfig = boreas;
      };

      # Use the same home configuration during a NixOS rebuild and when
      # running Home Manager on its own.
      homeModules = [
        ./home/${boreas.username}
        nix-flatpak.homeManagerModules.nix-flatpak
        {
          local.capabilities.graphics.cuda = true;
          local.capabilities.hardware.asusRog = true;
        }
        # Use separate package repositories for Claude Code and Codex so we
        # can update either tool independently.
        {
          nixpkgs.overlays = [
            claude-code.overlays.default
            codex-cli.overlays.default
          ];
        }
        catppuccin.homeModules.catppuccin
        inputs.omp.homeManagerModules.default
      ];
    in
    {
      # Build the laptop's system configuration with `nixos-rebuild build --flake .#boreas`.
      nixosConfigurations = {
        boreas = nixpkgs.lib.nixosSystem {
          specialArgs = {
            inherit inputs unstable;
            hostConfig = boreas;
          };

          modules = [
            nixos-hardware.nixosModules.asus-zephyrus-gu603h
            ./hosts/boreas
            sysc-greet.nixosModules.default

            # Include the user's home configuration in the system build so
            # `nixos-rebuild switch` applies both together.
            home-manager.nixosModules.home-manager

            {
              # Running Home Manager as part of NixOS doesn't install the
              # home-manager command. Install it here so the user can also
              # build or apply the home configuration on its own.
              users.users.${boreas.username}.packages = [
                home-manager.packages.${boreas.system}.default
              ];

              home-manager = {
                # Include user packages in each NixOS system version so rebuilding
                # or rolling back the laptop also selects the matching set of user packages.
                useUserPackages = true;

                extraSpecialArgs = homeSpecialArgs;

                # If a file is in the way, Home Manager can back it up by
                # adding .nixos-hm-backup to its name before installing the managed file.
                backupFileExtension = "nixos-hm-backup";

                # Stop if creating that backup would overwrite an earlier one.
                overwriteBackup = false;

                users.${boreas.username} = {
                  imports = homeModules;
                };
              };
            }
          ];
        };
      };

      # Build just the user's home configuration with
      # `home-manager build --flake '.#olaolu@boreas'`.
      homeConfigurations = {
        "${boreas.username}@boreas" = home-manager.lib.homeManagerConfiguration {
          pkgs = nixpkgs.legacyPackages.${boreas.system};

          extraSpecialArgs = homeSpecialArgs;

          modules = homeModules;
        };
      };
    };
}
