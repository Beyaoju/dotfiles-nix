{
  description = "Shared Home Manager configuration for macOS and Omarchy";

  inputs = {
    nixpkgs.url = "git+https://github.com/NixOS/nixpkgs?ref=refs/heads/nixos-26.05&shallow=1";
    nixpkgs-darwin.url = "git+https://github.com/NixOS/nixpkgs?ref=refs/heads/nixpkgs-26.05-darwin&shallow=1";

    herdr-nixpkgs.url = "git+https://github.com/NixOS/nixpkgs?ref=refs/heads/nixos-unstable&shallow=1";
    rust-overlay = {
      url = "git+https://github.com/oxalica/rust-overlay?ref=refs/heads/master&shallow=1";
      inputs.nixpkgs.follows = "herdr-nixpkgs";
    };

    home-manager = {
      url = "git+https://github.com/nix-community/home-manager?ref=refs/heads/release-26.05&shallow=1";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-darwin = {
      url = "git+https://github.com/nix-darwin/nix-darwin?ref=refs/heads/nix-darwin-26.05&shallow=1";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };

    brew-src = {
      url = "git+https://github.com/Homebrew/brew?ref=refs/tags/7.0.15&shallow=1";
      flake = false;
    };

    nix-homebrew = {
      url = "git+https://github.com/zhaofengli/nix-homebrew?ref=refs/heads/main&shallow=1";
      inputs.brew-src.follows = "brew-src";
    };

    herdr = {
      url = "git+https://github.com/herdrdev/herdr?ref=refs/tags/v0.8.0&shallow=1";
      inputs.nixpkgs.follows = "herdr-nixpkgs";
      inputs.rust-overlay.follows = "rust-overlay";
    };
  };

  outputs =
    inputs@{
      self,
      nixpkgs,
      nixpkgs-darwin,
      home-manager,
      nix-darwin,
      nix-homebrew,
      ...
    }:
    let
      users = {
        macos = [
          "austinb"
          "beyaoju"
        ];
        omarchy = "beyaoju";
      };
      darwinSystemFor =
        username:
        nix-darwin.lib.darwinSystem {
          system = "aarch64-darwin";
          specialArgs = {
            inherit inputs username;
          };
          modules = [
            nix-homebrew.darwinModules.nix-homebrew
            ./hosts/macos.nix
            home-manager.darwinModules.home-manager
            {
              home-manager = {
                useGlobalPkgs = true;
                useUserPackages = true;
                backupFileExtension = "hm-backup";
                extraSpecialArgs = {
                  inherit inputs username;
                };
                users.${username}.imports = [ ./modules/home.nix ];
              };
            }
          ];
        };
      omarchyHomeFor =
        username:
        home-manager.lib.homeManagerConfiguration {
          pkgs = nixpkgs.legacyPackages.x86_64-linux;
          extraSpecialArgs = {
            inherit inputs username;
          };
          modules = [
            ./modules/home.nix
            ./hosts/omarchy.nix
          ];
        };
    in
    {
      # bin/apply-* call these with `id -un`, so any account can apply without
      # being named here. The named outputs below are the accounts CI checks.
      lib = {
        mkDarwin = darwinSystemFor;
        mkOmarchyHome = omarchyHomeFor;
      };

      homeConfigurations.omarchy = omarchyHomeFor users.omarchy;

      darwinConfigurations = nixpkgs.lib.genAttrs users.macos darwinSystemFor;

      checks = nixpkgs.lib.recursiveUpdate {
        x86_64-linux.omarchy = self.homeConfigurations.omarchy.activationPackage;
        aarch64-darwin = nixpkgs.lib.mapAttrs (_username: config: config.system) self.darwinConfigurations;
      } (import ./checks/all.nix { inherit self nixpkgs; });

      formatter = {
        x86_64-linux = nixpkgs.legacyPackages.x86_64-linux.nixfmt;
        aarch64-darwin = nixpkgs-darwin.legacyPackages.aarch64-darwin.nixfmt;
      };
    };
}
