# hetznix

Spin up ephemeral NixOS hosts on Hetzner Cloud for testing.

One shared base snapshot (pinned nixos-25.11 + SSH + admin user + nix-flakes)
clones into new VMs in ~30 seconds. Per-project config is layered on top via
`nixos-rebuild --target-host`. Tear down and start fresh as often as you
want.

## Prerequisites

- `hcloud` CLI (`nix profile install nixpkgs#hcloud` or whatever you use)
- A Hetzner Cloud API token with write access
- An SSH public key you're willing to authorize on the test VMs

## Configuration

`hetznix` reads config from three sources, in this precedence (first wins):

1. **Environment variables** — explicit always beats config files, so CI
   and one-off overrides work.
2. **`./.env`** — per-project, lives next to the flake you're testing.
3. **`$XDG_CONFIG_HOME/hetznix/env`** — user-global (typically
   `~/.config/hetznix/env`).

Both files use plain `KEY=value` lines. `#` starts a comment. Optional
double-quotes around values are stripped. No shell interpolation.

### Recommended split

**`~/.config/hetznix/env`** (secrets, user-wide):

```
HCLOUD_TOKEN=hcl_...
SSH_KEY_PUBLIC=/home/you/.ssh/id_ed25519.pub
```

**`./.env`** (per-project, checked in if you like — no secrets):

```
HETZNIX_NAME=migrant-test
HETZNIX_TYPE=cpx21
HETZNIX_LOCATION=hel1
```

All variables have sensible defaults; only `HCLOUD_TOKEN` is actually
required.

## Quickstart

```sh
# One-time: bake the shared base snapshot (~10 min)
nix run github:brett/hetznix -- base save

# Per test session (~1-2 min from base)
cd ~/workspace/your-project
nix run github:brett/hetznix -- up --flake '.#hetznerTest'
nix run github:brett/hetznix -- ssh
nix run github:brett/hetznix -- destroy

# When nixpkgs moves, refresh the base
nix run github:brett/hetznix -- base refresh
```

Without a base snapshot, `up` falls back to a full `nixos-anywhere` install
(5-10 min per run) and nudges you to run `base save`.

## Consumer flake

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-25.11";
    hetznix.url = "github:brett/hetznix";
  };

  outputs = { self, nixpkgs, hetznix }: {
    nixosConfigurations.hetznerTest = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        hetznix.nixosModules.base
        ({ pkgs, ... }: {
          users.users.admin.openssh.authorizedKeys.keys = [
            "ssh-ed25519 AAAA... you@example"
          ];
          networking.hostName = "hetznerTest";

          # whatever you're testing
          services.migrant = {
            enable = true;
            users = [ "admin" ];
          };

          system.stateVersion = "25.11";
        })
      ];
    };
  };
}
```

`hetznix.nixosModules.base` pulls in disko, grub BIOS, serial console,
OpenSSH, nix-flakes, passwordless-sudo `admin` user, and the
first-boot-reset service that regenerates `/etc/machine-id` and
`/etc/ssh/ssh_host_*` when a snapshot clone boots for the first time.

## Commands

```
hetznix up --flake <ref> [--name N] [--from-scratch]
hetznix ssh [--name N] [-- cmd...]
hetznix destroy [--name N]
hetznix list

hetznix base save [--flake <ref>]     # default: github:brett/hetznix#base
hetznix base refresh [--flake <ref>]
hetznix base show
hetznix base delete
```

Environment/config variables (override in any of the three tiers above):

| Var                    | Default                       |
|------------------------|-------------------------------|
| `HCLOUD_TOKEN`         | (required)                    |
| `SSH_KEY_PUBLIC`       | `~/.ssh/id_ed25519.pub`       |
| `HETZNIX_TYPE`         | `cpx11`                       |
| `HETZNIX_LOCATION`     | `hel1`                        |
| `HETZNIX_IMAGE`        | `debian-12` (full-install fallback only) |
| `HETZNIX_NAME`         | `hetznix-test`                |
| `HETZNIX_SSH_KEY_NAME` | `hetznix`                     |

## Troubleshooting

- **`ssh: Permission denied`** after `up`: wait 20-30s for NixOS to finish
  booting + first-boot-reset to regenerate host keys. `hetznix up` waits
  for SSH before exiting, but the first connection from your own client
  may race if the VM rebooted between install and your ssh.

- **`the token you have provided is invalid`**: `HCLOUD_TOKEN` is unset or
  wrong. Check `$XDG_CONFIG_HOME/hetznix/env`, the project's `.env`, or
  export it in your shell.

- **`a base snapshot already exists`** when running `base save`: use
  `hetznix base refresh` to replace, or `hetznix base delete` first.
  Intentional — prevents accidental orphaned snapshots.
