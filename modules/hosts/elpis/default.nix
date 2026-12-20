{ inputs, config, ... }:
let
  flakeConfig = config;
  modules = [
    "workstation"

    "claude-code"
  ];
in
{
  flake = {
    nixosConfigurations.elpis = flakeConfig.flake.lib.mkSystems.linux "elpis";
    modules.nixos."hosts/elpis".imports =
      (flakeConfig.flake.lib.loadNixosAndHmModules flakeConfig modules)
      ++ [
        inputs.nixos-hardware.nixosModules.common-pc
        (inputs.nixos-hardware + "/common/cpu/intel/coffee-lake")
        (inputs.nixos-hardware + "/common/gpu/nvidia/pascal")
      ];
  };
}
