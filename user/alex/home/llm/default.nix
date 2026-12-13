{ pkgs, ... }:
let
  agentCommit = import ./agent-commit { inherit pkgs; };
  runPlanHeadless = import ./run-plan-headless { inherit pkgs agentCommit; };
  llmStateStatus = import ./llm-state-status { inherit pkgs; };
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
  ];

  customScript.agentCommit = "${agentCommit}/bin/agent-commit";
  customScript.llmStateStatus = "${llmStateStatus}/bin/llm-state-status";
}
