let
  compressor = {
    type = "ladspa";
    name = "compressor";
    plugin = "sc4_1882";
    label = "sc4";
    control = {
      "RMS/peak" = 0;
      "Attack time (ms)" = 20;
      "Release time (ms)" = 350;
      "Threshold level (dB)" = -28;
      "Ratio (1:n)" = 4;
      "Knee radius (dB)" = 6;
      "Makeup gain (dB)" = 5;
    };
  };

  limiter = {
    type = "ladspa";
    name = "limiter";
    plugin = "fast_lookahead_limiter_1913";
    label = "fastLookaheadLimiter";
    control = {
      "Input gain (dB)" = 0;
      "Limit (dB)" = -1.5;
      "Release time (s)" = 0.1;
    };
  };
in
{
  nodes = [
    compressor
    limiter
  ];
  links = [
    {
      output = "compressor:Left output";
      input = "limiter:Input 1";
    }
    {
      output = "compressor:Right output";
      input = "limiter:Input 2";
    }
  ];
  inputs = [
    "compressor:Left input"
    "compressor:Right input"
  ];
  outputs = [
    "limiter:Output 1"
    "limiter:Output 2"
  ];
}
