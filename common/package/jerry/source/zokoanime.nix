''
  zokoanime_referrer=https://zokoanime.video/
  zokoanime_key=(111 116 97 107 117 45 101 109 98 101 100 45 118 49)
  zokoanime_head_length=560

  zokoanime_decode() {
  	local byte index value octal
  	base64 -d <<<"$1" 2>/dev/null | od -v -An -tu1 -w14 | while read -r -a byte; do
  		octal=""
  		for index in "''${!byte[@]}"; do
  			value=$((byte[index] ^ zokoanime_key[index]))
  			octal+="\\0$((value / 64))$((value / 8 % 8))$((value % 8))"
  		done
  		printf '%b' "$octal"
  	done | tr -d '\0'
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
  	local result
  	[[ -s $directory/zokoanime-dub.entry && ! -f $directory/zokoanime.verdict ]] || return 0
  	if has_audio_track "$(<"$directory/work/zokoanime-dub.master")"; then
  		result=english
  	else
  		result=$(compare_sample zokoanime)
  		if [[ -z $result && -f $directory/zokoanime-sub.entry && ! -s $directory/zokoanime-sub.entry ]]; then
  			result=unknown
  		fi
  	fi
  	[[ -z $result ]] || publish zokoanime.verdict <<<"$result"
  }

  zokoanime_sample() {
  	local voice=$1 height=$2 path=''${3%%/master.m3u8*}
  	path=''${path/\/p\///s/}
  	request_sample "zokoanime-$voice" "$zokoanime_referrer" "$height" "$path/$height/seg_00010.ts.jpg"
  	zokoanime_settle
  }

  zokoanime_entry() {
  	local voice=$1 page blob address master list link height subtitle_process pattern='window\.__P="([A-Za-z0-9+/=]+)"'
  	local -A sample_process=()
  	page=$(request "''${zokoanime_referrer}stream/mal/$mal_id/$episode/$voice") || true
  	if [[ ! $page =~ $pattern ]]; then
  		publish_no_stream "zokoanime-$voice"
  		return
  	fi
  	blob=''${BASH_REMATCH[1]}
  	address=$(zokoanime_address "$blob")
  	if [[ -z $address ]]; then
  		publish_no_stream "zokoanime-$voice"
  		return
  	fi

  	zokoanime_subtitle "$blob" >"$directory/work/zokoanime-$voice.subtitle" &
  	subtitle_process=$!
  	if $dubbed; then
  		for height in 360 720 1080; do
  			zokoanime_sample "$voice" "$height" "$address" &
  			sample_process[$height]=$!
  		done
  	fi
  	master=$(request -e "$zokoanime_referrer" "$address") || true
  	printf '%s\n' "$address" >"$directory/work/zokoanime-$voice.address"
  	printf '%s' "$master" >"$directory/work/zokoanime-$voice.master"
  	wait "$subtitle_process"

  	list=$(quality_list "$master")
  	if has_audio_track "$master"; then
  		link=$address
  	else
  		link=$(pick_quality "$list" "$quality")
  		link=''${link:+$(resolve_address "$address" "''${link#* }")}
  	fi
  	if [[ -z $link ]] || { [[ $voice == dub ]] && has_audio_track "$master" && ! has_english_track "$master"; }; then
  		publish_no_stream "zokoanime-$voice"
  		return
  	fi
  	publish_stream "zokoanime-$voice" "$link" "$zokoanime_referrer" \
  		"$(zokoanime_language "$voice" "$master")" "$(<"$directory/work/zokoanime-$voice.subtitle")"
  	if $dubbed; then
  		zokoanime_settle
  		for height in "''${!sample_process[@]}"; do
  			[[ $'\n'$list != *$'\n'"$height "* ]] || wait "''${sample_process[$height]}"
  		done
  	fi
  }

  zokoanime_dub_entry() {
  	zokoanime_entry dub
  	if [[ ! -s $directory/zokoanime-dub.entry ]]; then
  		publish zokoanime.verdict <<<none
  	fi
  }

  zokoanime_race() {
  	{ zokoanime_entry sub && zokoanime_settle; } &
  	zokoanime_dub_entry &
  	wait
  	if [[ ! -f $directory/zokoanime.verdict ]]; then
  		compare_voice zokoanime "$zokoanime_referrer" | publish zokoanime.verdict
  	fi
  }
''
