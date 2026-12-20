{ lib, config, ... }:
let
  inherit (config.flake) modules;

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

  missing = lib.filter (name: !(modules.nixos ? ${name} || modules.homeManager ? ${name})) profile;
  pick =
    class:
    lib.throwIf (missing != [ ]) "workstation: unknown modules ${toString missing}" (
      map (name: modules.${class}.${name} or { }) profile
    );
in
{
  flake.modules = {
    nixos.workstation = {
      imports = pick "nixos";

      security.tpm2.enable = true;
      services.tailscale.extraSetFlags = [ "--accept-routes" ];
    };

    homeManager.workstation = { pkgs, ... }: {
      imports = pick "homeManager";

      home.packages = [
        pkgs.calibre
        # pkgs.logseq # TODO broken due to https://github.com/NixOS/nixpkgs/issues/521305
        pkgs.slack # eww
      ];
    };
  };
}
