{ lib, pkgs }:
let
  repo-name = pkgs.writeShellApplication {
    name = "starship-repo-name";
    runtimeInputs = with pkgs; [ git ];
    text = ''
      common_dir=$(git rev-parse --path-format=absolute --git-common-dir)
      repo_root=''${common_dir%/*}

      printf '%s' "''${repo_root##*/}"
    '';
  };
in
{
  command = lib.getExe repo-name;
  shell = [ "sh" ];
  when = true;
  require_repo = true;
  format = " [$output]($style)";
  style = "bold fg:#e84e31";
}
