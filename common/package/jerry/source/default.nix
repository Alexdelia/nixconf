{
  pkgs,
  curl ? pkgs.curl,
}:
pkgs.writeShellApplication {
  name = "jerry-source";
  runtimeInputs = [
    curl
    pkgs.diffutils
    pkgs.gnused
    pkgs.jaq
    pkgs.openssl
    pkgs.uutils-coreutils-noprefix
  ];
  inheritPath = false;
  excludeShellChecks = [ "SC2016" ];
  text = ''
    ${import ./state.nix}
    ${import ./request.nix}
    ${import ./playlist.nix}
    ${import ./comparison.nix}
    ${import ./zokoanime.nix}
    ${(import ./hd1.nix { inherit (pkgs) lib; }).text}
    race() {
    	mal_id=$1 episode=$2 quality=$4 subs_language=$5
    	mkdir -p "$directory/work"
    	if [[ $3 == dub ]]; then
    		dubbed=true
    		zokoanime_race &
    		hd1_race &
    		wait
    	else
    		dubbed=false
    		zokoanime_entry sub
    	fi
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
