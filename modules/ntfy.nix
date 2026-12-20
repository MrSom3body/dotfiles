{ config, ... }:
let
  inherit (config.flake) meta;
in
{
  flake.modules.nixos.ntfy =
    { config, lib, ... }:
    let
      users = {
        karun.role = "admin";

        beszel.access = [ "alerts:wo" ];
        borgmatic.access = [ "alerts:wo" ];
        gatus.access = [ "alerts:wo" ];

        arr.access = [
          "seerr:wo"
          "prowlarr:wo"
          "radarr:wo"
          "sonarr:wo"
          "bazarr:wo"
        ];
        miniflux.access = [ "miniflux:wo" ];
        wallos.access = [ "subscriptions:wo" ];
      };
    in
    {
      sops = {
        secrets = lib.mapAttrs' (
          name: _:
          lib.nameValuePair "ntfy-user-hashes/${name}" {
            sopsFile = ../secrets/${config.networking.hostName}/ntfy.yaml;
          }
        ) users;

        templates."ntfy.env".content = ''
          NTFY_AUTH_USERS='${
            lib.concatMapAttrsStringSep "," (
              name: user: "${name}:${config.sops.placeholder."ntfy-user-hashes/${name}"}:${user.role or "user"}"
            ) users
          }'
        '';
      };

      services = {
        cloudflared.tunnels.${config.networking.hostName}.ingress."${meta.services.ntfy.domain}" = {
          service = "https://localhost:443";
          originRequest.originServerName = meta.services.ntfy.domain;
        };

        caddy.virtualHosts."${meta.services.ntfy.domain}".extraConfig = ''
          reverse_proxy http://localhost:${toString meta.services.ntfy.port}
        '';

        ntfy-sh = {
          enable = true;
          environmentFile = config.sops.templates."ntfy.env".path;
          settings = {
            listen-http = "127.0.0.1:${toString meta.services.ntfy.port}";
            base-url = meta.services.ntfy.url;
            behind-proxy = true;

            auth-file = "/var/lib/ntfy-sh/user.db";
            auth-default-access = "deny-all";
            auth-access = lib.concatLists (
              lib.mapAttrsToList (name: user: map (rule: "${name}:${rule}") (user.access or [ ])) users
            );

            attachment-cache-dir = "/var/lib/ntfy-sh/attachments";
            cache-file = "/var/lib/ntfy-sh/cache-file.db";
          };
        };
      };
    };
}
