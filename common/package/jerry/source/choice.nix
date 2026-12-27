{ uncheckedLimit, checkedLimit }:
''
  unchecked_limit=${toString uncheckedLimit}
  checked_limit=${toString checkedLimit}

  has_stream() {
  	[[ -s $directory/$1.entry ]]
  }

  answer() {
  	printf '%s\n' "$1"
  	[[ -z ''${2:-} ]] || cat "$directory/$2.entry"
  }

  known_verdict() {
  	local source=$1
  	if [[ -f $directory/$source.verdict ]]; then
  		printf '%s\n' "$(<"$directory/$source.verdict")"
  	elif $ended; then
  		has_stream "$source-dub" && printf 'unknown\n' || printf 'none\n'
  	fi
  }

  choose_without_dub() {
  	local hd1=$1
  	if has_stream zokoanime-sub; then
  		answer original zokoanime-sub
  	elif [[ ! -f $directory/zokoanime-sub.entry ]] && ! $ended; then
  		return 1
  	elif [[ $hd1 == same ]]; then
  		answer same_audio hd1-dub
  	else
  		answer missing
  	fi
  }

  choose_dub() {
  	local elapsed=$1 zokoanime hd1
  	zokoanime=$(known_verdict zokoanime)
  	hd1=$(known_verdict hd1)
  	if [[ -z $hd1 ]] && ((elapsed >= checked_limit)); then
  		hd1=timed_out
  	fi

  	case $zokoanime:$hd1 in
  		english:* | different:* | unknown:*) answer match zokoanime-dub ;;
  		same:different | same:unknown | none:different | none:unknown) answer match hd1-dub ;;
  		same:same | same:none) answer same_audio zokoanime-dub ;;
  		same:timed_out) answer timed_out zokoanime-dub ;;
  		none:?*) choose_without_dub "$hd1" ;;
  		:*)
  			((elapsed >= unchecked_limit)) || return 1
  			if has_stream zokoanime-dub; then
  				answer match zokoanime-dub
  			elif [[ $hd1 == different || $hd1 == unknown ]]; then
  				answer match hd1-dub
  			else
  				return 1
  			fi
  			;;
  		*) return 1 ;;
  	esac
  }

  choose_sub() {
  	if has_stream zokoanime-sub; then
  		answer match zokoanime-sub
  	elif [[ -f $directory/zokoanime-sub.entry ]] || $ended; then
  		answer missing
  	else
  		return 1
  	fi
  }

  wait_event() {
  	local elapsed=$1 limit
  	for limit in "$unchecked_limit" "$checked_limit"; do
  		if ((elapsed < limit)); then
  			read -r -t "$(((limit - elapsed) / 1000)).$(printf '%03d' $(((limit - elapsed) % 1000)))" -u "$event" || true
  			return
  		fi
  	done
  	read -r -u "$event"
  }

  choose() {
  	local voice=$1 start=''${EPOCHREALTIME/./} elapsed ended
  	while true; do
  		[[ -f $directory/end ]] && ended=true || ended=false
  		elapsed=$(((''${EPOCHREALTIME/./} - start) / 1000))
  		! "choose_$voice" "$elapsed" || return 0
  		wait_event "$elapsed"
  	done
  }
''
