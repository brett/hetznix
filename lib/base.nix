{ config, lib, pkgs, ... }:

# Project-agnostic base for the shared snapshot. OpenSSH with
# key-only auth, a passwordless-sudo 'admin' user whose authorized
# keys are set by the consumer flake (or by HETZNIX_SSH_KEY at
# 'base save' time), nix with flakes enabled, minimal tooling.
#
# Consumers that need extra packages or users layer them on top via
# their own nixosConfigurations.hetznerTest.

{
  services.openssh = {
    enable = true;
    settings = {
      PermitRootLogin = lib.mkDefault "prohibit-password";
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
    };
  };

  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    trusted-users = [ "root" "@wheel" ];
  };

  users.users.admin = {
    isNormalUser = true;
    extraGroups = [ "wheel" ];
    # authorizedKeys is set by the consumer config. Left unset here so
    # that 'hetznix base save' can inject HETZNIX_SSH_KEY at build
    # time without colliding with consumer definitions.
  };

  security.sudo.wheelNeedsPassword = false;

  environment.systemPackages = with pkgs; [
    curl
    git
    vim
  ];

  networking.firewall.allowedTCPPorts = [ 22 ];
}
