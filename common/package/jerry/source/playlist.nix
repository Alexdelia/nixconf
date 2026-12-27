''
  has_audio_track() {
  	[[ $1 == *TYPE=AUDIO* ]]
  }

  has_english_track() {
  	local pattern='TYPE=AUDIO[^'$'\n'"]*LANGUAGE=\"(en|eng|en-[^\"]*)\""
  	[[ $1 =~ $pattern ]]
  }

  quality_list() {
  	local line height=""
  	while IFS= read -r line; do
  		if [[ $line =~ ^#EXT-X-STREAM-INF:.*RESOLUTION=[0-9]+x([0-9]+) ]]; then
  			height=''${BASH_REMATCH[1]}
  		elif [[ -n $height && -n $line && $line != \#* ]]; then
  			printf '%s %s\n' "$height" "$line"
  			height=""
  		fi
  	done <<<"$1" | sort -rn
  }

  pick_quality() {
  	local list=$1 wanted=''${2%p} line
  	if [[ $wanted == worst ]]; then
  		printf '%s\n' "''${list##*$'\n'}"
  		return
  	fi
  	while IFS= read -r line; do
  		[[ ''${line%% *} != "$wanted" ]] || break
  		line=""
  	done <<<"$list"
  	printf '%s\n' "''${line:-''${list%%$'\n'*}}"
  }

  resolve_address() {
  	local base=''${1%%\?*} path=$2
  	case $path in
  		https://*) printf '%s\n' "$path" ;;
  		*) printf '%s/%s\n' "''${base%/*}" "$path" ;;
  	esac
  }
''
