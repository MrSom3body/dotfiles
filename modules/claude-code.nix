{
  flake.modules.homeManager.claude-code = { pkgs, ... }: {
    home.packages = [ pkgs.claude-agent-acp ];
    programs.claude-code.enable = true;
  };
}
