{ config, lib, pkgs, ... }:

# On first boot after a snapshot clone, regenerate machine-id and
# SSH host keys so every spun-up instance has a unique identity.
# Without this, every VM cloned from the base snapshot would have
# identical keys/ids — fine technically for ephemeral testing, but
# wrong enough to trip up host-key-pinning on the client side and to
# be a subtle footgun in anything that uses machine-id for tracking.
#
# Sentinel lives under /var/lib (writable) rather than /etc (mostly
# NixOS-managed). The service runs before sshd so sshd picks up the
# fresh keys on its first start.

let
  sentinel = "/var/lib/hetznix/first-boot-done";
in
{
  systemd.services.hetznix-first-boot-reset = {
    description = "Regenerate machine-id and SSH host keys on first boot";
    wantedBy = [ "multi-user.target" ];
    before = [ "sshd.service" "systemd-logind.service" ];
    after = [ "local-fs.target" ];

    unitConfig.ConditionPathExists = "!${sentinel}";

    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };

    path = with pkgs; [ systemd openssh coreutils ];

    script = ''
      set -eu

      install -d -m 0755 "$(dirname ${sentinel})"

      # Machine-id: delete both the canonical file and the dbus copy,
      # regenerate, then re-link the dbus copy (NixOS stock layout).
      rm -f /etc/machine-id /var/lib/dbus/machine-id
      systemd-machine-id-setup
      if [ -d /var/lib/dbus ]; then
        ln -sf /etc/machine-id /var/lib/dbus/machine-id
      fi

      # SSH host keys: delete all types, let ssh-keygen -A regenerate
      # rsa + ed25519 + ecdsa with NixOS-compatible paths.
      rm -f /etc/ssh/ssh_host_*
      ssh-keygen -A

      touch "${sentinel}"
    '';
  };
}
