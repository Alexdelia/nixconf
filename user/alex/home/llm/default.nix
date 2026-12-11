{ pkgs, ... }:
let
  agentCommit = import ./agent-commit { inherit pkgs; };
in
{
  home.packages = [ agentCommit ];

  customScript.agentCommit = "${agentCommit}/bin/agent-commit";
}
