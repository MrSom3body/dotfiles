{ lib, ... }: {
  flake.modules.nixos.nixos = {
    networking = {
      domain = "sndh.dev";

      nftables.enable = true;
      useDHCP = lib.mkDefault true;

      useNetworkd = true;
      networkmanager = {
        enable = lib.mkDefault false;
        dns = "systemd-resolved";
      };
    };

    services = {
      # network discovery, mDNS
      avahi = {
        enable = lib.mkDefault true;
        nssmdns4 = true;
        settings.publish = {
          disable-publishing = false;
          publish-domain = true;
          disable-user-service-publishing = true;
        };
      };
    };
  };
}
