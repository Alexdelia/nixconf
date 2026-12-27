{ jerry }:
''
  jerry_scene() {
  	scene "$1"
  	export HOME="$PWD/$scene/home" TMPDIR="$PWD/$scene/temporary" FAKE_DESKTOP_DIR="$PWD/$scene/desktop"
  	mkdir -p "$HOME/.config/jerry" "$HOME/.local/share/jerry" "$TMPDIR" "$FAKE_DESKTOP_DIR"
  	printf 'provider=zokoanime\nuse_external_menu=true\nanime_menu=fake-menu\n' >"$HOME/.config/jerry/jerry.conf"
  	printf 'token' >"$HOME/.local/share/jerry/anilist_token.txt"
  	printf '7' >"$HOME/.local/share/jerry/anilist_user_id.txt"
  	touch "$FAKE_CURL_DIR/body" "$FAKE_DESKTOP_DIR/notification" "$FAKE_DESKTOP_DIR/mpv.log"
  	printf '{"data":{"Media":{"idMal":48849}}}' | serve https://graphql.anilist.co
  	desktop position 10
  	desktop search "$(printf '100\timage\tSonny Boy\t0\t12\tFINISHED\t2021\t80\t12')"
  	desktop voice english
  	desktop episode 1
  }

  desktop() {
  	printf '%s\n' "$2" >"$FAKE_DESKTOP_DIR/$1"
  }

  serve_voice() {
  	local voice=$1 letter=$2 track=''${3:-}
  	serve_page "$voice" "$episode/$voice" "$track"
  	serve_master "$episode/$voice" 1080
  	audio "$letter" 70000 | serve_segment "$episode/$voice" 1080 seg_00010
  }

  play() {
  	timeout 60 ${jerry}/bin/.jerry-wrapped "$@" </dev/null >"$PWD/$scene/output" 2>&1 || true
  	expect_nothing_left
  }

  expect_nothing_left() {
  	sleep 0.2
  	[[ -z $(ls "$TMPDIR") ]] || fail "temporary file left: $(find "$TMPDIR") $(<"$PWD/$scene/output")"
  	if pgrep -x -l 'jerry-source|curl'; then fail "process left behind"; fi
  }

  expect_option() {
  	rg -q -x -F -e "$1" "$FAKE_DESKTOP_DIR/mpv" || fail "mpv without $1: $(<"$FAKE_DESKTOP_DIR/mpv")"
  }

  expect_no_option() {
  	if rg -F -e "$1" "$FAKE_DESKTOP_DIR/mpv"; then fail "mpv with $1"; fi
  }

  expect_play_count() {
  	expect "mpv run" "$1" "$(wc -l <"$FAKE_DESKTOP_DIR/mpv.log")"
  }

  expect_notification() {
  	rg -q -x -F -e "-e Sonny Boy $1 -t 5000" "$FAKE_DESKTOP_DIR/notification" ||
  		fail "no notification '$1': $(<"$FAKE_DESKTOP_DIR/notification")"
  }

  expect_no_voice_notification() {
  	if rg 'dub|stream' "$FAKE_DESKTOP_DIR/notification"; then fail "unexpected notification"; fi
  }
''
