{ pkgs, ... }:
pkgs.writeShellApplication {
  name = "claude-status-line";
  runtimeInputs = with pkgs; [
    coreutils
    git
    jaq
    jq
  ];
  inheritPath = false;
  excludeShellChecks = [ "SC2016" ];
  text = builtins.readFile ./status-line.sh;
}
