{
  config,
  lib,
  pkgs,
  ...
}:
{
  programs.brave.webApps.monkeytype =
    lib.mkIf (config.hostOption.entertainment.gaming || config.hostOption.work)
      {
        name = "monkeytype";
        url = "https://monkeytype.com/";
        icon = pkgs.fetchurl {
          url = "https://monkeytype.com/images/icons/general_icon_x512.png";
          hash = "sha256-5N7+WLS2o5ISVaiCScAfn3K44linz2YTQpWzP8L0Dl4=";
        };
        categories = [ "Game" ];
      };
}
