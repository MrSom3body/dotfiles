{ lib, ... }: {
  flake.modules.homeManager.hyprland =
    { config, osConfig, ... }:
    let
      sleepCmd = osConfig.services.logind.settings.Login.HandleLidSwitch or "suspend";
      dpms = action: "hyprctl dispatch 'hl.dsp.dpms({ action = \"${action}\" })'";
    in
    {
      services.hypridle = {
        enable = true;

        settings =
          let
            isLocked = command: "pgrep -x hyprlock && ${command}";
            isDischarging = command: "grep Discharging /sys/class/power_supply/BAT*/status -q && ${command}";
            hasNoBattery = command: "ls -d /sys/class/power_supply/BAT* >/dev/null 2>&1 || ${command}";
          in
          {
            general = {
              lock_cmd = "pgrep -x hyprlock || ${lib.getExe config.programs.hyprlock.package}";
              unlock_cmd = "pkill -x -SIGUSR1 hyprlock";
              before_sleep_cmd = "loginctl lock-session";
              after_sleep_cmd = dpms "on";
            };

            listener = [
              {
                timeout = 10;
                on-timeout = "brightnessctl --save";
                on-resume = "brightnessctl --restore";
              }
              {
                timeout = 30;
                on-timeout = "brightnessctl --device *:kbd_backlight --save set 0";
                on-resume = "brightnessctl --device *:kbd_backlight --restore";
              }
              {
                timeout = 50;
                on-timeout = "brightnessctl set 50%-";
              }
              {
                timeout = 110;
                on-timeout = "brightnessctl set 50%-";
              }
              {
                timeout = 120;
                on-timeout = "pgrep -x hyprlock || hyprlock --grace 3";
              }
              {
                timeout = 140;
                on-timeout = dpms "off";
                on-resume = dpms "on";
              }

              # If already locked
              {
                timeout = 15;
                on-timeout = isLocked "brightnessctl set 75%-";
              }
              {
                timeout = 20;
                on-timeout = isLocked (dpms "off");
                on-resume = dpms "on";
              }

              # If discharging
              {
                timeout = 600;
                on-timeout = isDischarging "systemctl ${sleepCmd}";
              }

              # If there is no battery
              {
                timeout = 1800;
                on-timeout = hasNoBattery "systemctl ${sleepCmd}";
              }
            ];
          };
      };

    };
}
