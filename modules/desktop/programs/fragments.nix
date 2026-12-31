{
  flake.modules.homeManager.desktop = { pkgs, ... }: {
    home.packages = [
      pkgs.stable.fragments # TODO switch back to unstable when build works again
    ];
  };
}
