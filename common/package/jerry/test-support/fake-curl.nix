{ pkgs }:
pkgs.writeShellApplication {
  name = "curl";
  runtimeInputs = [ pkgs.uutils-coreutils-noprefix ];
  text = ''
    address=() target=() output="" report=false

    while (($#)); do
    	case $1 in
    		-o) output=$2 && shift 2 ;;
    		-d) printf '%s\n' "$2" >>"$FAKE_CURL_DIR/body" && shift 2 ;;
    		-w) report=true && shift 2 ;;
    		-A | -e | -H | -X | -m | -r | --capath | --connect-timeout) shift 2 ;;
    		-*) shift ;;
    		*) address+=("$1") && target+=("$output") && output="" && shift ;;
    	esac
    done

    answer() {
    	local name=''${1#https://} file=$2
    	name=''${name//[^A-Za-z0-9.-]/_}
    	printf '%s\n' "$1" >>"$FAKE_CURL_DIR/log"
    	[[ ! -f $FAKE_CURL_DIR/$name.delay ]] || sleep "$(<"$FAKE_CURL_DIR/$name.delay")"

    	if [[ -f $FAKE_CURL_DIR/$name.stall ]]; then
    		rm "$FAKE_CURL_DIR/$name.stall"
    		return 28
    	fi
    	if [[ -f $FAKE_CURL_DIR/$name.silent ]]; then
    		sleep 3
    		return 28
    	fi

    	if [[ ! -f $FAKE_CURL_DIR/$name ]]; then
    		! $report || printf '%s 404-22 \n' "$file"
    		return 22
    	fi

    	if [[ -f $FAKE_CURL_DIR/$name.cut ]]; then
    		head -c 1000 "$FAKE_CURL_DIR/$name" >"$file"
    		printf '%s 206-18 bytes 0-65535/%s\n' "$file" "$(stat -c %s "$FAKE_CURL_DIR/$name")"
    		return 18
    	fi

    	if $report; then
    		tail -c 65536 "$FAKE_CURL_DIR/$name" >"$file"
    		printf '%s 206-0 bytes 0-65535/%s\n' "$file" "$(stat -c %s "$FAKE_CURL_DIR/$name")"
    	else
    		cat "$FAKE_CURL_DIR/$name" >"''${file:-/dev/stdout}"
    	fi
    }

    process=() status=0
    for index in "''${!address[@]}"; do
    	answer "''${address[index]}" "''${target[index]}" &
    	process+=("$!")
    done
    for item in "''${process[@]}"; do
    	wait "$item" || status=$?
    done
    exit "$status"
  '';
}
