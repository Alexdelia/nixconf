''
  zokoanime_referrer=https://zokoanime.video/
  zokoanime_key="111 116 97 107 117 45 101 109 98 101 100 45 118 49"
  zokoanime_head_length=560

  zokoanime_decode() {
  	base64 -d <<<"$1" 2>/dev/null | od -v -An -tu1 -w14 | gawk -v key_text="$zokoanime_key" '
  		BEGIN { split(key_text, key) }
  		{
  			for (position = 1; position <= NF; position++) {
  				code = xor($position, key[position])
  				if (code) printf "%c", code
  			}
  		}
  	'
  }

  zokoanime_address() {
  	local blob=$1 length text pattern='"src":"(https://[^"]+/master\.m3u8[^"]*)"'
  	for length in "$zokoanime_head_length" "''${#blob}"; do
  		text=$(zokoanime_decode "''${blob:0:length}") || true
  		if [[ $text =~ $pattern ]]; then
  			printf '%s\n' "''${BASH_REMATCH[1]}"
  			return
  		fi
  	done
  }

  zokoanime_subtitle() {
  	zokoanime_decode "$1" |
  		jaq -r --arg language "$subs_language" \
  			'first(.subtitles[]? | select((.label // "")[1:] | startswith($language)) | .src) // ""' 2>/dev/null || true
  }

  zokoanime_language() {
  	local voice=$1 master=$2
  	if ! has_audio_track "$master"; then
  		return
  	fi
  	[[ $voice == sub ]] && printf 'ja,zh,ko\n' || printf 'en,eng\n'
  }

  zokoanime_settle() {
  	local result=""
  	[[ -s $directory/zokoanime-dub.entry && ! -f $directory/zokoanime.verdict ]] || return 0
  	if has_audio_track "$(<"$directory/work/zokoanime-dub.master")"; then
  		result=english
  	elif [[ $(compare_sample zokoanime) == same ]]; then
  		result=same
  	elif [[ -f $directory/zokoanime-sub.entry && ! -s $directory/work/zokoanime-sub.address ]]; then
  		result=unknown
  	fi
  	[[ -z $result ]] || publish zokoanime.verdict <<<"$result"
  }

  zokoanime_sample() {
  	local voice=$1 height=$2 path=''${3%%/master.m3u8*}
  	path=''${path/\/p\///s/}
  	request_sample "zokoanime-$voice" "$zokoanime_referrer" "$height" "$path/$height/seg_00010.ts.jpg"
  	zokoanime_settle
  }

  zokoanime_no_stream() {
  	local voice=$1
  	publish_no_stream "zokoanime-$voice"
  	if [[ $voice == dub ]]; then
  		publish zokoanime.verdict <<<none
  	fi
  }

  zokoanime_link() {
  	local voice=$1 address=$2 master=$3 stream_list=$4 link
  	if ! has_audio_track "$master"; then
  		link=$(pick_quality "$stream_list" "$quality")
  		[[ -z $link ]] || resolve_address "$address" "''${link#* }"
  	elif [[ $voice == sub ]] || has_english_track "$master"; then
  		printf '%s\n' "$address"
  	fi
  }

  zokoanime_entry() {
  	local voice=$1 page blob address="" master stream_list link height subtitle_process pattern='window\.__P="([A-Za-z0-9+/=]+)"'
  	local -A sample_process=()
  	page=$(request "''${zokoanime_referrer}stream/mal/$mal_id/$episode/$voice") || true
  	if [[ $page =~ $pattern ]]; then
  		blob=''${BASH_REMATCH[1]}
  		address=$(zokoanime_address "$blob")
  	fi
  	if [[ -z $address ]]; then
  		zokoanime_no_stream "$voice"
  		zokoanime_settle
  		return
  	fi

  	zokoanime_subtitle "$blob" >"$directory/work/zokoanime-$voice.subtitle" &
  	subtitle_process=$!
  	if $dubbed; then
  		for height in 360 1080; do
  			zokoanime_sample "$voice" "$height" "$address" &
  			sample_process[$height]=$!
  		done
  	fi
  	master=$(request -e "$zokoanime_referrer" "$address") || true
  	printf '%s\n' "$address" >"$directory/work/zokoanime-$voice.address"
  	printf '%s' "$master" >"$directory/work/zokoanime-$voice.master"
  	wait "$subtitle_process"

  	stream_list=$(quality_list "$master")
  	link=$(zokoanime_link "$voice" "$address" "$master" "$stream_list")
  	if [[ -n $link ]]; then
  		publish_stream "zokoanime-$voice" "$link" "$zokoanime_referrer" \
  			"$(zokoanime_language "$voice" "$master")" "$(<"$directory/work/zokoanime-$voice.subtitle")"
  	else
  		zokoanime_no_stream "$voice"
  	fi

  	zokoanime_settle
  	for height in "''${!sample_process[@]}"; do
  		if [[ ! -f $directory/zokoanime.verdict ]] && [[ -z $stream_list || $'\n'$stream_list == *$'\n'"$height "* ]]; then
  			wait "''${sample_process[$height]}"
  		fi
  	done
  }

  zokoanime_race() {
  	zokoanime_entry sub &
  	zokoanime_entry dub &
  	wait
  	if [[ ! -f $directory/zokoanime.verdict ]]; then
  		compare_voice zokoanime "$zokoanime_referrer" | publish zokoanime.verdict
  	fi
  }
''
