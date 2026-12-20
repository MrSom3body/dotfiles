{ config, ... }:
let
  inherit (config.flake.lib) modulesFor;

  profile = [
    "borgmatic"
    "desktop"
    "dev"
    "hyprland"
    "media"
    "messaging"
    "office"
    "shell"

    "adb"
    "antigravity-cli"
    "atuin"
    "bluetooth"
    "copilot-cli"
    # "design"
    "distrobox"
    "emulation"
    "flatpak"
    "lanzaboote"
    "libvirtd"
    "logitech"
    "opentabletdriver"
    "podman"
    "printing"
    "smartd"
    "proton"
  ];
in
{
  flake.modules = {
    nixos.workstation = {
      imports = modulesFor "nixos" profile;

      security.tpm2.enable = true;
      services.tailscale.extraSetFlags = [ "--accept-routes" ];
    };

    homeManager.workstation = { pkgs, ... }: {
      imports = modulesFor "homeManager" profile;

      home.packages = [
        pkgs.calibre
        # pkgs.logseq # TODO broken due to https://github.com/NixOS/nixpkgs/issues/521305
        pkgs.slack # eww
      ];
    };
  };
}
