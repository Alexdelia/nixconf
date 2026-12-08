{ config, lib, ... }:
{
  home.sessionVariables = lib.mkIf config.targets.genericLinux.enable {
    COLORTERM = "truecolor";
  };
}
