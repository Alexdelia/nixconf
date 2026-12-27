{
  pkgs,
  curl ? pkgs.curl,
}:
pkgs.writeShellApplication {
  name = "jerry-source";
  runtimeInputs = [
    curl
    pkgs.jaq
    pkgs.uutils-coreutils-noprefix
  ];
  inheritPath = false;
  excludeShellChecks = [ "SC2016" ];
  text = ''
    ${import ./state.nix}
    ${import ./request.nix}
    ${import ./playlist.nix}
    ${import ./zokoanime.nix}
    race() {
    	mal_id=$1 episode=$2 quality=$4 subs_language=$5
    	mkdir -p "$directory/work"
    	zokoanime_entry "$3"
    	publish end </dev/null
    }

    command=$1 directory=$2
    shift 2
    open_event

    case $command in
    	race) race "$@" ;;
    esac
  '';
}
