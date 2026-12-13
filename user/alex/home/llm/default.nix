{ pkgs, ... }:
let
  agentCommit = import ./agent-commit { inherit pkgs; };
  runPlanHeadless = import ./run-plan-headless { inherit pkgs agentCommit; };
in
{
  imports = [
    ./claude.nix
    ./opencode.nix
  ];

  home.packages = [
    agentCommit
    runPlanHeadless
  ];

  customScript.agentCommit = "${agentCommit}/bin/agent-commit";
}
