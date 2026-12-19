{ config, ... }:
let
  inherit (config.flake) meta;
in
{
  flake.modules.homeManager.laptop =
    {
      lib,
      options,
      pkgs,
      ...
    }:
    let
      battery-info = pkgs.writeShellApplication {
        name = "hyprlock-battery-info";
        text = builtins.readFile ./battery-info.sh;
      };
    in
    {
      # only when the hyprlock module (from the hyprland module) is loaded
      config = lib.optionalAttrs (options.programs.hyprlock ? infoLines) {
        programs.hyprlock.infoLines = lib.mkBefore [ (lib.getExe battery-info) ];
      };
    };

  flake.modules.homeManager.hyprland =
    {
      config,
      lib,
      osConfig,
      pkgs,
      ...
    }:
    let
      media-info = pkgs.writeShellApplication {
        name = "hyprlock-media-info";
        runtimeInputs = [ pkgs.playerctl ];
        text = builtins.readFile ./media-info.sh;
      };
      inherit (config.lib.stylix) colors;
      rgb = color: "rgb(${color})";
      sleepCmd = osConfig.services.logind.settings.Login.HandleLidSwitch or "suspend";
      cfg = config.programs.hyprlock;
      fingerprint = osConfig.services.fprintd.enable;
    in
    {
      options.programs.hyprlock.infoLines = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = "Commands whose output is shown, one per line, below the date on the lock screen.";
      };

      config.programs.hyprlock = {
        infoLines = [ (lib.getExe media-info) ];

        enable = true;

        settings = {
          general.hide_cursor = false;

          auth.fingerprint.enabled = fingerprint;

          background = {
            blur_size = 4;
            blur_passes = 2;
            brightness = 0.75;
          };

          input-field = {
            size = "300, 50";
            outline_thickness = 3;
            dots_size = 0.25;
            dots_spacing = 0.15;
            dots_center = true;
            dots_rounding = -1;
            fade_on_empty = false;
            placeholder_text = "<span foreground=\"##${colors.base05}\">󰌾  Logged in as <span foreground=\"##${colors.base0D}\"><i>$USER</i></span></span>";
            hide_input = false;
            rounding = -1;
            fail_text = "<i>$FAIL <b>($ATTEMPTS)</b></i>";
            capslock_color = rgb colors.base0A;

            position = "0, -70";
            halign = "center";
            valign = "center";
          };

          image = {
            path = "~/.face";
            size = 150;
            border_color = rgb colors.base0D;

            position = "0, 75";
            halign = "center";
            valign = "center";
          };

          label = [
            {
              text = "$TIME";
              color = rgb colors.base05;
              font_size = 90;
              font_family = config.stylix.fonts.sansSerif.name;
              position = "-30, 0";
              halign = "right";
              valign = "top";
            }
            {
              text = "cmd[update:60000] echo \"$(date +\"%A, %d %B %Y\")\"";
              color = rgb colors.base05;
              font_size = 25;
              font_family = config.stylix.fonts.sansSerif.name;
              position = "-30, -150";
              halign = "right";
              valign = "top";
            }
            {
              text = "Suspend";
              color = rgb colors.base05;
              position = "0, 10";
              halign = "center";
              valign = "bottom";
            }
          ]
          ++ lib.optional fingerprint {
            text = "$FPRINTPROMPT";
            color = rgb colors.base04;
            font_size = 14;
            font_family = config.stylix.fonts.sansSerif.name;
            position = "0, -125";
            halign = "center";
            valign = "center";
          }
          ++ lib.imap0 (i: cmd: {
            text = "cmd[update:1000] ${cmd}";
            color = rgb colors.base05;
            font_size = 18;
            font_family = config.stylix.fonts.sansSerif.name;
            position = "-30, ${toString (-210 - 43 * i)}";
            halign = "right";
            valign = "top";
          }) cfg.infoLines;

          shape = [
            {
              color = rgb colors.base00;
              onclick = "systemctl ${sleepCmd}";
              size = "120, 36"; # 10 (not visible) + 10 (from bottom) + 20 (arround text) + 16 (font)
              rounding = meta.appearance.border.radius;
              position = "0, 4";
              halign = "center";
              valign = "bottom";
            }
          ];
        };
      };
    };
}
