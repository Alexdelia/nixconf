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
  ];

  home.packages = [
    agentCommit
    runPlanHeadless
    llmStateStatus
    runMetrics
  ];

  customScript.agentCommit = "${agentCommit}/bin/agent-commit";
  customScript.llmStateStatus = "${llmStateStatus}/bin/llm-state-status";
  customScript.runMetrics = "${runMetrics}/bin/run-metrics";
}
