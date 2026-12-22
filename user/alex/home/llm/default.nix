{ config, pkgs, ... }:
let
  runPlanHeadless = import ./run-plan-headless {
    inherit pkgs;
    devFlow = config.devFlow.package;
    opencode = pkgs.unstable.opencode;
  };
  runMetrics = import ./run-metrics {
    inherit pkgs;
    opencode = pkgs.unstable.opencode;
  };
in
{
  imports = [
    ./claude.nix
    ./opencode.nix
    ./dev-flow
    ./wakatime-cli
  ];

  home.packages = [
    runPlanHeadless
    runMetrics
  ];

  customScript = {
    runMetrics = "${runMetrics}/bin/run-metrics";
  };
}
