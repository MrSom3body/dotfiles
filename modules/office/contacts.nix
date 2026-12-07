{ lib, config, ... }:
let
  inherit (config) flake;
  inherit (flake) meta;
  inherit (meta.users.karun) email;
in
{
  flake.modules.homeManager.office = { pkgs, config, ... }: {
    sops.secrets.dav-password.sopsFile = ../../secrets/user/calendars.yaml;

    accounts.contact = {
      basePath = "${config.xdg.dataHome}/contacts";
      accounts = {
        contacts = {
          khal = {
            enable = true;
            color = "dark cyan";
            addresses = [ email ];
            collections = [ "contacts" ];
          };
          remote = {
            type = "carddav";
            url = "https://dav.sndh.dev";
            userName = email;
            passwordCommand = [
              "cat"
              config.sops.secrets.dav-password.path
            ];
          };
          pimsync = {
            enable = true;
            extraPairDirectives = [
              {
                name = "collections";
                params = [ "all" ];
              }
              {
                name = "conflict_resolution";
                params = [
                  "cmd"
                  (lib.getExe pkgs.meld)
                ];
              }
            ];
          };
        };
      };
    };
  };
}
