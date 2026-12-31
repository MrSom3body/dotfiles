{ config, ... }:
let
  inherit (config.flake) meta;
in
{
  flake.modules.nixos.grimmory =
    { config, ... }:
    let
      inherit (config.networking) hostName;
      cfg = config.services.grimmory;
    in
    {
      sops.secrets.grimmory-db-password.sopsFile = ../secrets/${hostName}/grimmory.yaml;

      services = {
        caddy.virtualHosts.${meta.services.grimmory.domain}.extraConfig = ''
          reverse_proxy http://127.0.0.1:${toString meta.services.grimmory.port}
        '';

        grimmory = {
          enable = true;
          host = "127.0.0.1";
          inherit (meta.services.grimmory) port;
          booksDir = "/media/books";
          bookdropDir = "/media/bookdrop";
          database.passwordFile = config.sops.secrets.grimmory-db-password.path;
          environment.ALLOWED_ORIGINS = meta.services.grimmory.url;
        };

        mysql.settings.mysqld.bind-address = "127.0.0.1";

        borgmatic.settings = {
          source_directories = [ cfg.booksDir ];
          exclude_patterns = [ config.services.mysql.dataDir ];
          mariadb_databases = [
            {
              inherit (cfg.database) name;
              username = "root";
              mariadb_dump_command = "${config.services.mysql.package}/bin/mariadb-dump";
              mariadb_command = "${config.services.mysql.package}/bin/mariadb";
            }
          ];
        };
      };

      systemd.tmpfiles.rules = [
        "d ${cfg.booksDir} 0750 ${cfg.user} ${cfg.group} -"
        "d ${cfg.booksDir}/books 0750 ${cfg.user} ${cfg.group} -"
        "d ${cfg.booksDir}/manga 0750 ${cfg.user} ${cfg.group} -"
        "d ${cfg.bookdropDir} 0770 ${cfg.user} ${cfg.group} -"
      ];
    };
}
