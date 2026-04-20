{ lib, ... }:

# Hetzner Cloud specifics: disk layout (disko), bootloader, serial
# console. Consumers import this via hetznix.nixosModules.base, which
# also composes base.nix (ssh, admin user, nix-flakes) and
# first-boot-reset.nix (unique machine-id/ssh keys after snapshot
# clone).
#
# Note: disko.nixosModules.disko must be in the module list for
# 'disko.devices' to have effect. hetznix.nixosModules.base pulls it
# in; consumers who import this module directly must add disko too.

{
  disko.devices.disk.main = {
    device = "/dev/sda";
    type = "disk";
    content = {
      type = "gpt";
      partitions = {
        # 1 MiB BIOS boot partition for legacy GRUB. Hetzner Cloud
        # VMs still boot BIOS by default; switching to UEFI is an
        # open option but nothing gained for our use case.
        boot = {
          size = "1M";
          type = "EF02";
        };
        root = {
          size = "100%";
          content = {
            type = "filesystem";
            format = "ext4";
            mountpoint = "/";
          };
        };
      };
    };
  };

  # disko auto-populates boot.loader.grub.devices from disk.main.device;
  # we just enable grub and ensure BIOS mode.
  boot.loader.grub = {
    enable = true;
    efiSupport = false;
  };

  # Serial console — Hetzner Cloud's web console attaches to ttyS0.
  # Keep tty1 as the fallback physical console (useful for rescue).
  boot.kernelParams = [ "console=ttyS0,115200n8" "console=tty1" ];
  systemd.services."serial-getty@ttyS0".enable = true;

  networking.useDHCP = lib.mkDefault true;

  # Hetzner Cloud ships cloud-init user-data via a config-drive
  # filesystem. hetznix does not use it (nixos-anywhere handles
  # install), so leave the cloud-init service disabled to avoid
  # spurious failures at boot.
  services.cloud-init.enable = lib.mkDefault false;
}
