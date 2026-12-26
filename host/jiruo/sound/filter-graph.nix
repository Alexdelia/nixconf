{ lib, pkgs, ... }:
let
  eq = curve: import ./eq/graph.nix { inherit lib curve; };

  music = eq (import ./eq/curve/music.nix);
  dialog = eq (import ./eq/curve/dialog.nix);
  pebble = eq (import ./eq/curve/pebble.nix);
  dynamics = import ./dynamics/graph.nix;

  audioconvertRunsLastGraphFirst = lib.reverseList;

  wiredSinkRule = nodeName: chain: {
    matches = [
      {
        "media.class" = "Audio/Sink";
        "device.api" = "alsa";
        "node.name" = nodeName;
      }
    ];
    actions."create-filter-graph" = audioconvertRunsLastGraphFirst chain;
  };
in
{
  services.pipewire = {
    extraLadspaPackages = [ pkgs.ladspaPlugins ];

    wireplumber.extraConfig."90-filter-graph"."node.filter-graph.rules" = [
      (wiredSinkRule "~.*hdmi.*" [
        dialog
        dynamics
      ])
      (wiredSinkRule "~.*Creative_Pebble_Pro.*" [ pebble ])
      (wiredSinkRule "!~.*(hdmi|Creative_Pebble_Pro).*" [ music ])
    ];
  };

  environment.systemPackages = [ (import ./eq/cli.nix { inherit pkgs; }) ];
}
