{ lib, pkgs, ... }:
let
  text = lib.concatStringsSep "\n" (
    map builtins.readFile [
      ./git.sh
      ./duration.sh
      ./context.sh
      ./rate-limit.sh
      ./first-line-segment.sh
      ./context-segment.sh
      ./rate-limit-segment.sh
      ./render.sh
    ]
  );
in
pkgs.writeShellApplication {
  name = "claude-status-line";
  runtimeInputs = with pkgs; [
    coreutils
    git
    jaq
    jq
  ];
  inheritPath = false;
  bashOptions = [ "pipefail" ];
  excludeShellChecks = [ "SC2016" ];
  inherit text;
}
