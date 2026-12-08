{ lib, pkgs }:
let
  repo-name = pkgs.writeShellApplication {
    name = "starship-repo-name";
    runtimeInputs = with pkgs; [ git ];
    text = ''
      common_dir=$(git rev-parse --path-format=absolute --git-common-dir)
      common_name=''${common_dir##*/}

      case $common_name in
      .bare | .git)
      	repo_root=''${common_dir%/*}
      	printf '%s' "''${repo_root##*/}"
      	;;
      *)
      	printf '%s' "''${common_name%.git}"
      	;;
      esac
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
