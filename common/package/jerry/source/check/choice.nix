''
  fact() {
  	printf '%s' "''${2:-}" >"$directory/$1.draft"
  	mv "$directory/$1.draft" "$directory/$1"
  	[[ ! -p $directory/event ]] || printf '\n' 1<>"$directory/event"
  }

  stream() {
  	fact "$1.entry" "$(printf 'https://%s.test\nreferrer-%s\nlanguage-%s\nsubtitle-%s' "$1" "$1" "$1" "$1")"
  }

  known() {
  	local item name value
  	for item in "$@"; do
  		name=''${item%=*} value=''${item#*=}
  		case $value in
  			link) stream "$name" ;;
  			empty) fact "$name.entry" ;;
  			*) fact "$name.verdict" "$value" ;;
  		esac
  	done
  }

  expect_choice() {
  	local voice=$1 outcome=$2 entry=$3 least=$4 most=$5 start stop answer
  	start=''${EPOCHREALTIME/./}
  	answer=$(timeout 20 jerry-source choose "$directory" "$voice") || fail "no answer"
  	stop=''${EPOCHREALTIME/./}
  	expect outcome "$outcome" "$(sed -n 1p <<<"$answer")"
  	if [[ -n $entry ]]; then
  		expect entry "https://$entry.test referrer-$entry language-$entry subtitle-$entry" "$(sed 1d <<<"$answer" | paste -sd ' ')"
  	else
  		expect entry "" "$(sed 1d <<<"$answer")"
  	fi
  	(((stop - start) / 1000 >= least)) || fail "answered after $(((stop - start) / 1000)) ms, before $least"
  	(((stop - start) / 1000 <= most)) || fail "answered after $(((stop - start) / 1000)) ms, after $most"
  }

  for verdict in english different unknown; do
  	scene "zokoanime-$verdict"
  	known zokoanime-sub=link zokoanime-dub=link "zokoanime=$verdict"
  	expect_choice dub match zokoanime-dub 0 700
  done

  for verdict in different unknown; do
  	scene "zokoanime-same-hd1-$verdict"
  	known zokoanime-sub=link zokoanime-dub=link hd1-dub=link zokoanime=same "hd1=$verdict"
  	expect_choice dub match hd1-dub 0 700

  	scene "zokoanime-none-hd1-$verdict"
  	known zokoanime-sub=link zokoanime-dub=empty hd1-dub=link zokoanime=none "hd1=$verdict"
  	expect_choice dub match hd1-dub 0 700
  done

  for verdict in same none; do
  	scene "both-same-or-none-$verdict"
  	known zokoanime-sub=link zokoanime-dub=link hd1-dub=link zokoanime=same "hd1=$verdict"
  	expect_choice dub same_audio zokoanime-dub 0 700

  	scene "original-$verdict"
  	known zokoanime-sub=link zokoanime-dub=empty hd1-dub=link zokoanime=none "hd1=$verdict"
  	expect_choice dub original zokoanime-sub 0 700
  done

  scene only-hd1-same
  known zokoanime-sub=empty zokoanime-dub=empty hd1-dub=link zokoanime=none hd1=same
  expect_choice dub same_audio hd1-dub 0 700

  scene nothing
  known zokoanime-sub=empty zokoanime-dub=empty hd1-dub=empty zokoanime=none hd1=none
  expect_choice dub missing "" 0 700

  scene original-entry-late
  known zokoanime-dub=empty hd1-dub=empty zokoanime=none hd1=none
  { sleep 1 && known zokoanime-sub=link; } &
  expect_choice dub original zokoanime-sub 800 1700

  scene limit-link-not-compared
  known zokoanime-sub=link zokoanime-dub=link
  expect_choice dub match zokoanime-dub 950 1700

  scene limit-verdict-in-time
  known zokoanime-sub=link zokoanime-dub=link hd1-dub=link hd1=different
  { sleep 0.4 && known zokoanime=same; } &
  expect_choice dub match hd1-dub 350 900

  scene limit-same-waits
  known zokoanime-sub=link zokoanime-dub=link zokoanime=same
  { sleep 1.8 && known hd1-dub=link hd1=different; } &
  expect_choice dub match hd1-dub 1700 2600

  scene limit-same-timed-out
  known zokoanime-sub=link zokoanime-dub=link zokoanime=same
  expect_choice dub timed_out zokoanime-dub 2950 3900

  scene limit-none-waits
  known zokoanime-sub=link zokoanime-dub=empty zokoanime=none
  { sleep 1.8 && known hd1-dub=link hd1=different; } &
  expect_choice dub match hd1-dub 1700 2600

  scene limit-none-timed-out
  known zokoanime-sub=link zokoanime-dub=empty zokoanime=none
  expect_choice dub original zokoanime-sub 2950 3900

  scene limit-none-timed-out-without-original
  known zokoanime-sub=empty zokoanime-dub=empty zokoanime=none
  expect_choice dub missing "" 2950 3900

  scene limit-pending-hd1-ready
  known hd1-dub=link hd1=different
  expect_choice dub match hd1-dub 950 1700

  scene limit-pending-hd1-same
  known hd1-dub=link hd1=same
  { sleep 3.6 && known zokoanime-dub=link; } &
  expect_choice dub match zokoanime-dub 3500 4400

  scene end-without-fact
  fact end
  expect_choice dub missing "" 0 700

  scene end-with-link-only
  known zokoanime-dub=link
  fact end
  expect_choice dub match zokoanime-dub 0 700

  scene original-voice-link
  known zokoanime-sub=link
  expect_choice sub match zokoanime-sub 0 700

  scene original-voice-late
  { sleep 0.4 && known zokoanime-sub=link; } &
  expect_choice sub match zokoanime-sub 350 1100

  scene original-voice-empty
  known zokoanime-sub=empty
  expect_choice sub missing "" 0 700

  scene no-network
  race dub &
  expect_choice dub missing "" 0 1500
  wait

  scene killed-race
  serve_late "$zokoanime/48849/1/dub" 30
  setsid jerry-source race "$directory" 48849 1 dub "" nglish &
  leader=$!
  sleep 1
  pgrep -g "$leader" >/dev/null || fail "race not started"
  kill -- "-$leader"
  wait "$leader" || true
  sleep 0.3
  if pgrep -g "$leader"; then fail "process left behind"; fi
''
