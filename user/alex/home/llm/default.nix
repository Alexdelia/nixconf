{ pkgs, ... }:
let
  agentCommit = import ./agent-commit { inherit pkgs; };
  llmStateStatus = import ./llm-state-status { inherit pkgs; };
in
{
  home.packages = [
    agentCommit
    llmStateStatus
  ];

  customScript.agentCommit = "${agentCommit}/bin/agent-commit";
  customScript.llmStateStatus = "${llmStateStatus}/bin/llm-state-status";
}
