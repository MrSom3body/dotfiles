{ inputs, config, ... }:
let
  flakeConfig = config;
  modules = [
    "workstation"

    "claude-code"
    "gaming"
  ];
in
{
  flake = {
    nixosConfigurations.elpis = flakeConfig.flake.lib.mkSystems.linux "elpis";
    modules.nixos."hosts/elpis".imports = (flakeConfig.flake.lib.loadNixosAndHmModules modules) ++ [
      inputs.nixos-hardware.nixosModules.common-pc
      (inputs.nixos-hardware + "/common/cpu/intel/coffee-lake")
      (inputs.nixos-hardware + "/common/gpu/nvidia/pascal")
    ];
    modules.nixos."hosts/elpis".hardware.nvidia.powerManagement.enable = true;
  };
}
