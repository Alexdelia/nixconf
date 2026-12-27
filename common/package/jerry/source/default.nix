{
  pkgs,
  curl ? pkgs.curl,
  uncheckedLimit ? 1500,
  checkedLimit ? 6000,
}:
pkgs.writeShellApplication {
  name = "jerry-source";
  runtimeInputs = [
    curl
    pkgs.diffutils
    pkgs.gawk
    pkgs.gnused
    pkgs.jaq
    pkgs.openssl
    pkgs.uutils-coreutils-noprefix
  ];
  inheritPath = false;
  excludeShellChecks = [ "SC2016" ];
  text = ''
    export LC_ALL=C

    ${import ./state.nix}
    ${import ./request.nix { inherit (pkgs) cacert; }}
    ${import ./playlist.nix}
    ${import ./comparison.nix}
    ${import ./zokoanime.nix}
    ${(import ./hd1.nix { inherit (pkgs) lib; }).text}
    ${import ./choice.nix { inherit uncheckedLimit checkedLimit; }}
    race() {
    	mal_id=$1 episode=$2 quality=$4 subs_language=$5
    	trap 'publish end </dev/null' EXIT
    	mkdir "$directory/work"
    	if [[ $3 == dub ]]; then
    		dubbed=true
    		touch "$directory"/work/{zokoanime,hd1}-{sub,dub}.sample
    		zokoanime_race &
    		hd1_race &
    		wait
    	else
    		dubbed=false
    		zokoanime_entry sub
    	fi
    }

    command=$1 directory=$2
    shift 2
    open_event

    case $command in
    	race) race "$@" ;;
    	choose) choose "$@" ;;
    esac
  '';
}
