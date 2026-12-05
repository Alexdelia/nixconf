{ lib, curve }:
let
  bandList = import ./band.nix curve;
in
{
  nodes = map (band: {
    type = "builtin";
    inherit (band) name;
    label = band.type;
    control = {
      Freq = band.freq;
      Q = band.q;
      Gain = band.gain;
    };
  }) bandList;

  links = lib.zipListsWith (from: to: {
    output = "${from.name}:Out";
    input = "${to.name}:In";
  }) bandList (lib.tail bandList);
}
