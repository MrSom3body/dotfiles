{ config, ... }: {
  flake.modules.homeManager.desktop.imports = [ config.flake.modules.homeManager.syncthing ];
}
