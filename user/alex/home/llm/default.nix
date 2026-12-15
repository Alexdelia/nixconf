{ pkgs, ... }:
let
  agentCommit = import ./agent-commit { inherit pkgs; };
  runPlanHeadless = import ./run-plan-headless {
    inherit pkgs agentCommit;
    opencode = pkgs.unstable.opencode;
  };
  llmStateStatus = import ./llm-state-status { inherit pkgs; };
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
  ];

  home.packages = [
    agentCommit
    runPlanHeadless
    llmStateStatus
    runMetrics
  ];

  customScript = {
    agentCommit = "${agentCommit}/bin/agent-commit";
    llmStateStatus = "${llmStateStatus}/bin/llm-state-status";
    runMetrics = "${runMetrics}/bin/run-metrics";
  };
}
