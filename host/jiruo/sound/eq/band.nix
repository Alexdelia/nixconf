curve:
let
  peakingBandList = [
    {
      name = "b31";
      freq = 31;
    }
    {
      name = "b63";
      freq = 63;
    }
    {
      name = "b125";
      freq = 125;
    }
    {
      name = "b250";
      freq = 250;
    }
    {
      name = "b500";
      freq = 500;
    }
    {
      name = "b1k";
      freq = 1000;
    }
    {
      name = "b2k";
      freq = 2000;
    }
    {
      name = "b4k";
      freq = 4000;
    }
    {
      name = "b8k";
      freq = 8000;
    }
    {
      name = "b16k";
      freq = 16000;
    }
  ];

  preamp = {
    name = "preamp";
    type = "bq_highshelf";
    freq = 0;
    q = 1.0;
    gain = curve.preamp;
  };

  peaking =
    band:
    band
    // {
      type = "bq_peaking";
      q = 1.41;
      gain = curve.gain.${band.name};
    };
in
[ preamp ] ++ map peaking peakingBandList
