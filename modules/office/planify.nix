{ lib, ... }:
let
  lua = lib.generators.mkLuaInline;
in
{
  flake.modules.homeManager.office = { pkgs, ... }: {
    home.packages = [ pkgs.planify ];

    wayland.windowManager.hyprland.settings.bind = [
      {
        _args = [
          "SUPER + SPACE"
          (lua ''hl.dsp.exec_cmd("io.github.alainm23.planify.quick-add")'')
          { description = "Quick add task"; }
        ];
      }
    ];

    xdg.autostart.entries = [ "${pkgs.planify}/share/applications/io.github.alainm23.planify.desktop" ];
  };
}
