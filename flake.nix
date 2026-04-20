{
  description = "hetznix — spin up ephemeral NixOS hosts on Hetzner Cloud for testing";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-25.11";
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, disko }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
    in
    {
      # The CLI. 'nix run hetznix' or add to PATH.
      packages.${system} = {
        hetznix = pkgs.writeShellApplication {
          name = "hetznix";
          runtimeInputs = with pkgs; [ hcloud openssh jq coreutils gnugrep gnused gawk ];
          text = builtins.readFile ./bin/hetznix;
        };
        default = self.packages.${system}.hetznix;
      };

      apps.${system}.default = {
        type = "app";
        program = "${self.packages.${system}.hetznix}/bin/hetznix";
      };

      # NixOS modules that consumer flakes import.
      nixosModules = {
        # The Hetzner-specific bits (disko config + grub + serial
        # console). Requires disko.nixosModules.disko to be imported
        # alongside it; 'base' below pulls that in transitively so
        # consumers typically import 'base' instead.
        hetzner-base = ./lib/hetzner-base.nix;

        # The full stack a consumer wants: disko + hetzner-base +
        # base.nix (ssh, admin, nix-flakes) + first-boot-reset.
        base = { ... }: {
          imports = [
            disko.nixosModules.disko
            self.nixosModules.hetzner-base
            ./lib/base.nix
            ./lib/first-boot-reset.nix
          ];
        };

        default = self.nixosModules.base;
      };

      # The NixOS system that 'hetznix base save' installs on the
      # provisioning VM to produce the shared snapshot. Consumers
      # override this by pointing 'hetznix base save --flake <their>'.
      nixosConfigurations.base = nixpkgs.lib.nixosSystem {
        inherit system;
        modules = [
          disko.nixosModules.disko
          self.nixosModules.base
          ({ ... }: {
            # Consumer's SSH key is injected via the HETZNIX_SSH_KEY env
            # at build time (see bin/hetznix). Safe default for
            # testing without a real key.
            users.users.admin.openssh.authorizedKeys.keys = [
              (builtins.getEnv "HETZNIX_SSH_KEY")
            ];
            networking.hostName = "hetznix-base";
            system.stateVersion = "25.11";
          })
        ];
      };
    };
}
