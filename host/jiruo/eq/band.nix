let
  peaking = name: freq: gain: {
    inherit name freq gain;
    type = "bq_peaking";
    q = 1.41;
  };
in
[
  {
    name = "preamp";
    type = "bq_highshelf";
    freq = 0;
    q = 1.0;
    gain = -10;
  }
  (peaking "b31" 31 9)
  (peaking "b63" 63 9)
  (peaking "b125" 125 5)
  (peaking "b250" 250 0)
  (peaking "b500" 500 (-3))
  (peaking "b1k" 1000 (-3))
  (peaking "b2k" 2000 0)
  (peaking "b4k" 4000 5)
  (peaking "b8k" 8000 4)
  (peaking "b16k" 16000 3)
]
