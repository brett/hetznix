# hetznix

Spin up ephemeral NixOS hosts on Hetzner Cloud for testing.

## Quickstart

```sh
export HCLOUD_TOKEN=...
export SSH_KEY_PUBLIC=~/.ssh/id_ed25519.pub

# Once (~10 min): bake a base NixOS snapshot
nix run github:brett/hetznix -- base save

# Per test session (~1-2 min from a base snapshot)
cd ~/workspace/your-project
nix run github:brett/hetznix -- up --flake '.#hetznerTest'
nix run github:brett/hetznix -- ssh
nix run github:brett/hetznix -- destroy

# Later, when you want a fresh base
nix run github:brett/hetznix -- base refresh
```

## How it works

One shared base snapshot holds a project-agnostic NixOS (OpenSSH,
admin user, nix-flakes, minimal tooling). `hetznix up` clones the
snapshot into a running VM, then applies a per-project
`nixosConfigurations.hetznerTest` via `nixos-rebuild --target-host`.

Without a base snapshot, `up` falls back to a full `nixos-anywhere`
install (~5-10 min per run).

## Consuming from your flake

```nix
{
  inputs.hetznix.url = "github:brett/hetznix";

  outputs = { self, nixpkgs, hetznix }: {
    nixosConfigurations.hetznerTest = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        hetznix.nixosModules.base
        ({ ... }: {
          # whatever you want to test
          services.migrant = {
            enable = true;
            users = [ "admin" ];
          };
        })
      ];
    };
  };
}
```

## Status

Work in progress. CLI subcommands are stubbed; see `bd list` for the
implementation status.
