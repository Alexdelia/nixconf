''
  request_before() {
  	sed "/^menu $1\$/,\$d" "$FAKE_CURL_DIR/log" | rg -c -F -e "$2" || echo 0
  }

  request_count() {
  	rg -c -x -F -e "$1" "$FAKE_CURL_DIR/log" || echo 0
  }

  expect_no_lookup() {
  	if rg -F 'Media(id:' "$FAKE_CURL_DIR/body"; then fail "separate mal id lookup"; fi
  }

  expect_cancelled() {
  	expect_play_count 0
  	expect notification "" "$(<"$FAKE_DESKTOP_DIR/notification")"
  }

  search_scene() {
  	jerry_scene "$1"
  	desktop search "$(printf '100\timage\tSonny Boy\t0\t12\tFINISHED\t2021\t80\t12\t%s' "''${2-48849}")"
  	desktop episode.delay 1
  	serve_voice sub a
  	serve_voice dub b
  }

  search_scene search-episode-confirmed
  play --search
  expect_option https://host.test/p/1/dub/1080/index.m3u8
  expect "early request" 1 "$(request_before episode "$zokoanime/48849/1/dub")"
  expect "dub page request" 1 "$(request_count "$zokoanime/48849/1/dub")"
  expect_no_lookup

  search_scene search-other-episode
  episode=3
  serve_voice sub a
  serve_voice dub b
  desktop episode 3
  play --search
  expect_play_count 1
  expect_option https://host.test/p/3/dub/1080/index.m3u8

  search_scene search-other-episode-while-held
  serve "$zokoanime/48849/1/dub.delay" <<<30
  episode=3
  serve_voice sub a
  serve_voice dub b
  desktop episode 3
  play --search
  expect_option https://host.test/p/3/dub/1080/index.m3u8

  search_scene search-episode-cancelled
  serve "$zokoanime/48849/1/dub.delay" <<<30
  desktop episode ""
  play --search
  expect_cancelled

  search_scene search-original-voice
  desktop voice original
  play --search
  expect_option https://host.test/p/1/sub/1080/index.m3u8
  expect "early request" 0 "$(request_before episode "$zokoanime")"

  search_scene search-without-mal-id ""
  printf '{"data":{"Media":{"idMal":null}}}' | serve https://graphql.anilist.co
  play --search
  expect_play_count 0
  expect "zokoanime request" 0 "$(request_before never "$zokoanime")"
  rg -q "Sonny Boy not found" "$FAKE_DESKTOP_DIR/notification" || fail "no 'not found' notification"

  jerry_scene title-query
  printf '{"data":{"Media":{"idMal":48849},"Page":{"media":[{"id":100,"title":{"userPreferred":"Sonny Boy"},"coverImage":{"extraLarge":"image.jpg"},"startDate":{"year":2021},"episodes":12}]}}}' |
  	serve https://graphql.anilist.co
  serve_voice sub a
  serve_voice dub b
  play --dub sonny boy
  expect_option https://host.test/p/1/dub/1080/index.m3u8
  rg -q -F 'Media(id: 100) { idMal }' "$FAKE_CURL_DIR/body" || fail "no mal id lookup"

  list_entry() {
  	printf '{"id":1,"mediaId":%s,"status":"CURRENT","score":0,"progress":%s,"updatedAt":%s,"media":{"id":%s,"idMal":%s,"title":{"userPreferred":"%s"},"coverImage":{"extraLarge":"image"},"status":"FINISHED","episodes":12,"startDate":{"year":2021}}}' \
  		"$1" "$2" "$3" "$1" "$4" "$5"
  }

  continue_scene() {
  	jerry_scene "$1"
  	printf '{"data":{"MediaListCollection":{"lists":[{"entries":[%s,%s]}]}}}' \
  		"$(list_entry 200 4 10 48850 'Other Title')" "$(list_entry 100 0 20 48849 'Sonny Boy')" |
  		serve https://graphql.anilist.co
  	desktop list 100
  	desktop list.delay 1
  	printf '%b' "$2" >"$HOME/.local/share/jerry/voice"
  	serve_voice sub a
  	serve_voice dub b
  	title_id=48850 episode=5
  	serve_voice sub a
  	serve_voice dub b
  }

  continue_scene continue-first-title '100\tdub\n'
  play --continue
  expect "offered first" 100 "$(head -n 1 "$FAKE_DESKTOP_DIR/list.offered" | cut -f1)"
  expect_option https://host.test/p/1/dub/1080/index.m3u8
  expect "early request" 1 "$(request_before list "$zokoanime/48849/1/dub")"
  expect "dub page request" 1 "$(request_count "$zokoanime/48849/1/dub")"
  expect_no_lookup

  continue_scene continue-chosen-episode '100\tdub\n'
  play --continue -n 5
  expect "early request" 1 "$(request_before list "$zokoanime/48849/5/dub")"

  continue_scene continue-other-title '100\tdub\n200\tdub\n'
  serve "$zokoanime/48849/1/dub.delay" <<<30
  desktop list 200
  play --continue
  expect_play_count 1
  expect_option https://host.test/p/5/dub/1080/index.m3u8
  expect_option "--force-media-title=Other Title - Ep 5"
  expect_no_lookup

  continue_scene continue-other-title-original '100\tdub\n200\tsub\n'
  desktop list 200
  play --continue
  expect_option https://host.test/p/5/sub/1080/index.m3u8

  continue_scene continue-other-title-unsaved '100\tdub\n'
  serve "$zokoanime/48849/1/dub.delay" <<<30
  desktop list 200
  desktop voice.delay 2
  play --continue &
  timeout 10 bash -c 'until [[ -f $FAKE_DESKTOP_DIR/voice.offered ]]; do sleep 0.1; done' || fail "voice menu not opened"
  if pgrep -f 'jerry-source race'; then fail "first race runs under the voice menu"; fi
  wait "$!"
  expect_option https://host.test/p/5/dub/1080/index.m3u8

  continue_scene continue-original-voice '100\tsub\n'
  play --continue
  expect_option https://host.test/p/1/sub/1080/index.m3u8
  expect "early request" 0 "$(request_before list "$zokoanime")"

  continue_scene continue-unknown-voice ""
  play --continue
  expect_option https://host.test/p/1/dub/1080/index.m3u8
  expect "early request" 0 "$(request_before list "$zokoanime")"

  continue_scene continue-cancelled '100\tdub\n'
  serve "$zokoanime/48849/1/dub.delay" <<<30
  desktop list ""
  play --continue
  expect_cancelled
''
