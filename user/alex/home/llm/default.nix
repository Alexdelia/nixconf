{ pkgs, ... }:
let
  agentCommit = import ./agent-commit { inherit pkgs; };
  runPlanHeadless = import ./run-plan-headless {
    inherit pkgs agentCommit;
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
    agentCommit
    runPlanHeadless
    runMetrics
  ];

  customScript = {
    agentCommit = "${agentCommit}/bin/agent-commit";
    runMetrics = "${runMetrics}/bin/run-metrics";
  };
}
