{ config, ... }:
let
  inherit (config) flake;
in
{
  flake.modules.nixos.desktop =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      gcroot = "/nix/var/nix/gcroots/tack-patched/auto-upgrade";
    in
    {
      system.autoUpgrade = {
        enable = true;
        flake = flake.meta.uri;
        upgrade = false;
        operation = "boot";
        dates = "05:00";
      };

      systemd.services.nixos-upgrade = {
        path = [ pkgs.jq ];
        serviceConfig = {
          Restart = "on-failure";
          RestartSec = "5min";
        };
        unitConfig = {
          StartLimitIntervalSec = "1h";
          StartLimitBurst = 3;
        };
        preStart = ''
          echo "Waiting for systemd-networkd to have an online interface..."
          ${config.systemd.package}/lib/systemd/systemd-networkd-wait-online --any --dns -q

          src=$(nix flake metadata --json ${lib.escapeShellArg flake.meta.uri} | jq -r .path)

          if jq -e '[.[] | objects | .patched.path? // empty] | length > 0' "$src/.tack/pins.lock.json" >/dev/null; then
            echo "Materializing patched pins..."
            mkdir -p "$(dirname ${gcroot})"
            nix-build "$src/.tack" -A _patched -o ${gcroot} >/dev/null
          else
            rm -f ${gcroot}
          fi
        '';
      };
    };
}
