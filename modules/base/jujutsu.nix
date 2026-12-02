{ config, ... }:
let
  inherit (config.flake) meta;
in
{
  flake.modules.homeManager.homeManager = {
    programs.jujutsu = {
      enable = true;
      settings = {
        user = { inherit (meta.users.karun) name email; };

        signing = {
          backend = "gpg";
          inherit (meta.users.karun) key;
        };

        ui = {
          default-command = "l";
          diff-editor = ":builtin";
          pager = "less -FRXK";
        };

        aliases = {
          n = [ "new" ];
          e = [ "edit" ];
          l = [
            "log"
            "-r"
            "ancestors(reachable(@, mutable()), 2)"
          ];
          gf = [
            "git"
            "fetch"
          ];
          gp = [
            "git"
            "push"
          ];
        };

        revsets = {
          git-sign-on-push = "~signed() & mine()";
          bookmark-advance-to = "closest_pushable(@)";
        };

        revset-aliases."closest_pushable(to)" = ''
          heads(::to & mutable() & ~description(exact:"") & (~empty() | merges()))
        '';
      };
    };
  };
}
