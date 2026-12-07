{
  when = ''
    [ "$(git config --bool core.bare 2>/dev/null)" = true ] && git symbolic-ref -q HEAD >/dev/null
  '';
  command = ''
    common=$(git rev-parse --path-format=absolute --git-common-dir)
    case $(basename "$common") in
      .bare | .git) basename "$(dirname "$common")" ;;
      *) basename "$common" .git ;;
    esac
  '';
  shell = [
    "bash"
    "--noprofile"
    "--norc"
  ];
  format = "[$output]($style)[/](dimmed fg:#e84e31)";
  style = "bold fg:#e84e31";

  require_repo = true;
}
