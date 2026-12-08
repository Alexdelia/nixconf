{
  config,
  lib,
  ...
}:
{
  imports = [
    ./font.nix
    ./keyboard.nix
    ./keybind.nix
    ./locale.nix
    # ./record.nix
    # ./touchpad.nix
    ./window-manager.nix
    ./workspace.nix
    # ./panel.nix
    ./screenlocker.nix
    ./singleton.nix
  ];

  programs = {
    plasma = {
      enable = true;

      resetFiles = [
        # "${config.home.homeDirectory}/.gtkrc-2.0"
      ];

      configFile = {
        kdeglobals.KDE.AnimationDurationFactor = {
          value = 0;
          immutable = true;
        };

        kglobalshortcutsrc =
          config.programs.plasma.shortcuts |> lib.mapAttrs (_: lib.mapAttrs (_: _: { immutable = true; }));
      };

      workspace = {
        enableMiddleClickPaste = false;

        # colorScheme = "Breeze Dark";
        cursor = {
          theme = config.stylix.cursor.name;
          size = 24;
        };
        iconTheme = config.gtk.iconTheme.name;
        splashScreen.theme = "a2n.kuro";

        wallpaper = "${config.home.homeDirectory}/Pictures/wallpaper.png";
      };
    };
  };

  home.packages = [
    config.stylix.cursor.package
    config.gtk.iconTheme.package
  ];

  xdg.dataFile =
    config.xdg.desktopEntries
    |> lib.mapAttrs' (
      id: _:
      lib.nameValuePair "applications/${id}.desktop" {
        source = "${config.home.path}/share/applications/${id}.desktop";
      }
    );
}
