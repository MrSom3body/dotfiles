{
  flake.modules.homeManager.copilot-cli = { pkgs, ... }: {
    home.packages = [ pkgs.github-copilot-cli ];
  };
}
