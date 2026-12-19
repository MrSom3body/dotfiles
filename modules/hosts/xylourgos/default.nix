{ config, ... }:
let
  hostName = "xylourgos";
  modules = [
    "oracle-keep-alive" # DO NOT REMOVE

    "server"
    "shell"

    "atuin"
    "beszel"
    "borgmatic"
    "cloudflared"
    "firefox-send"
    "gatus"
    "glance"
    "kanidm"
    "karakeep"
    "microbin"
    "ntfy"
    "open-webui"
    "qemu-guest"
    "radicale"
    "searx"
    "stylix"
    "syncthing-server"
    "tailscale-exit-node"
    "topology"
    "wakapi"
  ];
in
{
  flake = {
    nixosConfigurations.${hostName} = config.flake.lib.mkSystems.linux-arm hostName;
    modules.nixos."hosts/${hostName}" = {
      imports = config.flake.lib.loadNixosAndHmModules config modules;

      services.openssh.openFirewall = false;
      services.avahi.enable = false;

      services.ollama.loadModels = [
        "gemma3:12b"
        "gemma3n:e4b"
        "qwen3:8b"
      ];
    };
  };
}
