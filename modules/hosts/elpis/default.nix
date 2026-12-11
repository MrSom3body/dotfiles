{ inputs, config, ... }:
let
  flakeConfig = config;
  modules = [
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
    "claude-code"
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
  flake = {
    nixosConfigurations.elpis = flakeConfig.flake.lib.mkSystems.linux "elpis";
    modules = {
      nixos."hosts/elpis" = {
        imports = (flakeConfig.flake.lib.loadNixosAndHmModules flakeConfig modules) ++ [
          inputs.nixos-hardware.nixosModules.common-pc
          (inputs.nixos-hardware + "/common/cpu/intel/coffee-lake")
          (inputs.nixos-hardware + "/common/gpu/nvidia/pascal")
        ];

        security.tpm2.enable = true;

        services.tailscale.extraSetFlags = [ "--accept-routes" ];
      };

      homeManager."hosts/elpis" = { pkgs, ... }: {
        home.packages = [
          pkgs.calibre
          # pkgs.logseq # TODO broken due to https://github.com/NixOS/nixpkgs/issues/521305
          pkgs.slack # eww
        ];
        wayland.windowManager.hyprland = {
          layout = "scrolling";
        };
      };
    };
  };
}
