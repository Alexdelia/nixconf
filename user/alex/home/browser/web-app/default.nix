{
  config,
  lib,
  ...
}:
let
  webAppOptions =
    { name, ... }:
    {
      options = {
        name = lib.mkOption {
          description = "launcher display name";
          type = lib.types.str;
          default = name;
        };

        url = lib.mkOption {
          description = "page opened in a standalone browser window";
          type = lib.types.str;
        };

        icon = lib.mkOption {
          description = "launcher icon";
          type = lib.types.path;
        };

        categories = lib.mkOption {
          description = "freedesktop menu categories";
          type = lib.types.listOf lib.types.str;
          default = [ ];
        };
      };
    };
in
{
  imports = [
    ./monkeytype.nix
  ];

  options.programs.brave.webApps = lib.mkOption {
    description = "sites launched as standalone browser windows through a desktop entry";
    type = lib.types.attrsOf (lib.types.submodule webAppOptions);
    default = { };
  };

  config.xdg.desktopEntries = lib.mapAttrs (_: app: {
    inherit (app) name icon categories;
    exec = "${config.dp.browser} --app=${app.url}";
  }) config.programs.brave.webApps;
}
