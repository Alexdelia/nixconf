{ lib, ... }:
let
  band = import ./band.nix;

  target = {
    analog = "alsa_output.pci-0000_00_1f.3.analog-stereo";
    spdif = "alsa_output.pci-0000_00_1f.3.iec958-stereo";
    hdmi = "alsa_output.pci-0000_01_00.1.hdmi-stereo";
    jabra = "alsa_output.usb-0b0e_Jabra_SOLEMATE_v1.34.0-00.analog-stereo";
  };

  node = map (band: {
    type = "builtin";
    inherit (band) name;
    label = band.type;
    control = {
      Freq = band.freq;
      Q = band.q;
      Gain = band.gain;
    };
  }) band;

  link = lib.zipListsWith (from: to: {
    output = "${from.name}:Out";
    input = "${to.name}:In";
  }) band (lib.tail band);

  toModule = name: target: {
    name = "libpipewire-module-filter-chain";
    args = {
      "node.description" = "eq ${name}";
      "media.name" = "eq ${name}";
      "filter.graph" = {
        nodes = node;
        links = link;
      };
      "audio.channels" = 2;
      "audio.position" = [
        "FL"
        "FR"
      ];
      "capture.props" = {
        "node.name" = "eq_input.${name}";
        "media.class" = "Audio/Sink";
        "filter.smart" = true;
        "filter.smart.name" = "eq.${name}";
        "filter.smart.target"."node.name" = target;
      };
      "playback.props" = {
        "node.name" = "eq_output.${name}";
        "target.object" = target;
        "node.passive" = true;
        "node.dont-fallback" = true;
        "node.linger" = true;
      };
    };
  };
in
{
  services.pipewire.extraConfig.pipewire."90-eq"."context.modules" =
    lib.mapAttrsToList toModule target;
}
