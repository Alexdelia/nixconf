''
  request_sample() {
  	local name=$1 referrer=$2 quality=$3 address=$4
  	request -r -65536 -e "$referrer" -o "$directory/work/$name.$quality.segment" \
  		-w '%{filename_effective} %{http_code}-%{exitcode} %header{content-range}\n' "$address" \
  		>>"$directory/work/$name.sample" || true
  }

  compare_sample() {
  	local source=$1 path status size other compared=""
  	while read -r path status size; do
  		[[ $status == 206-0 ]] || continue
  		other=''${path/"$source-sub."/"$source-dub."}
  		if [[ $(<"$directory/work/$source-dub.sample") != *"$other 206-0 "* ]]; then
  			continue
  		fi
  		compared=different
  		if [[ $(<"$directory/work/$source-dub.sample")$'\n' == *"$other 206-0 $size"$'\n'* ]] && cmp -s "$path" "$other"; then
  			compared=same
  			break
  		fi
  	done <"$directory/work/$source-sub.sample"
  	printf '%s\n' "$compared"
  }

  lowest_common_quality() {
  	local sub_list=$1 dub_list=$2 height path common=""
  	while read -r height path; do
  		[[ $'\n'$dub_list != *$'\n'"$height "* ]] || common=$height
  	done <<<"$sub_list"
  	printf '%s\n' "$common"
  }

  segment_list() {
  	local address=$1 referrer=$2
  	request -e "$referrer" "$address" | sed -e '/^#/d' -e '/^$/d' || true
  }

  request_missing_master() {
  	local source=$1 referrer=$2 voice file
  	for voice in sub dub; do
  		file="$directory/work/$source-$voice"
  		if [[ -s $file.address && ! -f $file.master ]]; then
  			request -e "$referrer" "$(<"$file.address")" >"$file.master" &
  		fi
  	done
  	wait
  }

  request_middle_sample() {
  	local source=$1 referrer=$2 height voice middle count list link
  	local -A quality_by_voice playlist_by_voice
  	request_missing_master "$source" "$referrer"
  	for voice in sub dub; do
  		[[ -s $directory/work/$source-$voice.master ]] || return 0
  		quality_by_voice[$voice]=$(quality_list "$(<"$directory/work/$source-$voice.master")")
  	done
  	height=$(lowest_common_quality "''${quality_by_voice[sub]}" "''${quality_by_voice[dub]}")
  	[[ -n $height ]] || return 0

  	for voice in sub dub; do
  		link=$(pick_quality "''${quality_by_voice[$voice]}" "$height")
  		playlist_by_voice[$voice]=$(resolve_address "$(<"$directory/work/$source-$voice.address")" "''${link#* }")
  		segment_list "''${playlist_by_voice[$voice]}" "$referrer" >"$directory/work/$source-$voice.list" &
  	done
  	wait

  	middle=""
  	for voice in sub dub; do
  		mapfile -t list <"$directory/work/$source-$voice.list"
  		count=''${#list[@]}
  		((count)) || return 0
  		[[ -n $middle ]] && ((middle <= count / 2)) || middle=$((count / 2))
  	done
  	for voice in sub dub; do
  		link=$(sed -n "$((middle + 1))p" "$directory/work/$source-$voice.list")
  		request_sample "$source-$voice" "$referrer" "$height-middle" \
  			"$(resolve_address "''${playlist_by_voice[$voice]}" "$link")" &
  	done
  	wait
  }

  compare_voice() {
  	local source=$1 referrer=$2 result
  	result=$(compare_sample "$source")
  	if [[ -z $result ]]; then
  		request_middle_sample "$source" "$referrer"
  		result=$(compare_sample "$source")
  	fi
  	printf '%s\n' "''${result:-unknown}"
  }
''
