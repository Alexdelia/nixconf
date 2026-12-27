''
  request_sample() {
  	local name=$1 referrer=$2 target=()
  	shift 2
  	while (($#)); do
  		target+=(-o "$directory/work/$name.$1.segment" "$2")
  		shift 2
  	done
  	request --parallel --parallel-immediate -r -65536 -e "$referrer" \
  		-w '%{filename_effective} %{http_code}-%{exitcode} %header{content-range}\n' "''${target[@]}" \
  		>"$directory/work/$name.sample" || true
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
  	local master_address=$1 quality_path=$2 referrer=$3 address line
  	address=$(resolve_address "$master_address" "$quality_path")
  	while IFS= read -r line; do
  		[[ -z $line || $line == \#* ]] || resolve_address "$address" "$line"
  	done < <(request -e "$referrer" "$address" || true)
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
  	local source=$1 referrer=$2 height voice middle count list
  	local -A quality_by_voice
  	request_missing_master "$source" "$referrer"
  	for voice in sub dub; do
  		[[ -s $directory/work/$source-$voice.master ]] || return 0
  		quality_by_voice[$voice]=$(quality_list "$(<"$directory/work/$source-$voice.master")")
  	done
  	height=$(lowest_common_quality "''${quality_by_voice[sub]}" "''${quality_by_voice[dub]}")
  	[[ -n $height ]] || return 0

  	for voice in sub dub; do
  		segment_list "$(<"$directory/work/$source-$voice.address")" \
  			"$(pick_quality "''${quality_by_voice[$voice]}" "$height" | cut -d ' ' -f 2-)" "$referrer" \
  			>"$directory/work/$source-$voice.list" &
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
  		request_sample "$source-$voice" "$referrer" "$height" \
  			"$(sed -n "$((middle + 1))p" "$directory/work/$source-$voice.list")" &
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
