{ checkConfig }:
{
  config,
  lib,
  ...
}:
{
  config = lib.mkIf (!config.targets.genericLinux.enable) {
    wayland.windowManager.sway.config.input = {
      "type:pointer" = {
        accel_profile = "flat";
        pointer_accel = "1";
      };

      "type:keyboard" = {
        xkb_layout = if !checkConfig then "qwerty-dev-ca" else "us";
        xkb_options =
          "caps:backspace" + lib.optionalString (!config.hostOption.backspace) ",custom:no_backspace";
      };
    }
    // lib.optionalAttrs config.hostOption.spec.laptop {
      "type:touchpad" = {
        tap = "enabled";
        natural_scroll = "enabled";
      };
    };
  };
}
