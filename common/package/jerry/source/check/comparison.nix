''
  two_voice_scene() {
  	scene "$1"
  	serve_page sub path/sub
  	serve_page dub path/dub
  	serve_master path/sub 360 720 1080
  	serve_master path/dub 360 720 1080
  }

  verdict() {
  	[[ -f $directory/$1.verdict ]] || fail "no $1 verdict"
  	expect "$1 verdict" "$2" "$(<"$directory/$1.verdict")"
  }

  two_voice_scene same-audio
  audio a 70000 | serve_segment path/sub 360 seg_00010
  audio a 70000 | serve_segment path/dub 360 seg_00010
  race dub
  verdict zokoanime same
  expect link https://host.test/p/path/dub/1080/index.m3u8 "$(entry_line zokoanime-dub 1)"
  expect sub-link https://host.test/p/path/sub/1080/index.m3u8 "$(entry_line zokoanime-sub 1)"

  two_voice_scene first-quality-decides
  audio c 70000 | serve_segment path/sub 1080 seg_00010
  audio c 70000 | serve_segment path/dub 1080 seg_00010
  audio a 70000 | serve_segment path/sub 360 seg_00010
  serve https://host.test/s/path/sub/360/seg_00010.ts.jpg.delay <<<4
  race dub &
  sleep 2
  verdict zokoanime same
  wait "$!"

  two_voice_scene one-matching-quality
  audio a 70000 | serve_segment path/sub 360 seg_00010
  audio b 70000 | serve_segment path/dub 360 seg_00010
  audio c 70000 | serve_segment path/sub 1080 seg_00010
  audio c 70000 | serve_segment path/dub 1080 seg_00010
  serve https://host.test/s/path/dub/1080/seg_00010.ts.jpg.delay <<<1
  race dub
  verdict zokoanime same

  scene sub-master-missing
  serve_page sub path/sub
  serve_page dub path/dub
  serve_master path/dub 360
  audio a 70000 | serve_segment path/sub 360 seg_00010
  audio a 70000 | serve_segment path/dub 360 seg_00010
  serve https://host.test/s/path/sub/360/seg_00010.ts.jpg.delay <<<1
  race dub
  expect_no_stream zokoanime-sub
  verdict zokoanime same

  scene absent-quality-not-awaited
  serve_page sub path/sub
  serve_page dub path/dub
  serve_master path/sub 1080
  serve_master path/dub 1080
  audio a 70000 | serve_segment path/sub 1080 seg_00010
  audio b 70000 | serve_segment path/dub 1080 seg_00010
  serve https://host.test/s/path/sub/360/seg_00010.ts.jpg.delay <<<4
  serve https://host.test/s/path/dub/360/seg_00010.ts.jpg.delay <<<4
  race dub &
  sleep 2
  verdict zokoanime different
  [[ -f $directory/end ]] || fail "race waits for an absent quality"
  wait "$!"

  scene absent-quality-before-playlist
  serve_page sub path/sub
  serve_page dub path/dub
  serve_master path/sub 808
  serve_master path/dub 808
  serve_playlist path/sub 808 seg_ 20
  serve_playlist path/dub 808 seg_ 20
  audio a 70000 | serve_segment path/sub 808 seg_10
  audio a 70000 | serve_segment path/dub 808 seg_10
  serve https://host.test/s/path/dub/360/seg_00010.ts.jpg.delay <<<4
  race dub &
  sleep 2
  verdict zokoanime same
  wait "$!"

  two_voice_scene other-size
  audio a 70000 | serve_segment path/sub 360 seg_00010
  audio a 700000 | serve_segment path/dub 360 seg_00010
  race dub
  verdict zokoanime different

  two_voice_scene other-byte
  audio a 70000 | serve_segment path/sub 360 seg_00010
  audio b 70000 | serve_segment path/dub 360 seg_00010
  race dub
  verdict zokoanime different

  two_voice_scene other-end
  audio a 70000 | serve_segment path/sub 360 seg_00010
  { audio a 66000 && audio b 4000; } | serve_segment path/dub 360 seg_00010
  race dub
  verdict zokoanime different

  two_voice_scene cut-segment
  audio a 70000 | serve_segment path/sub 360 seg_00010
  audio a 70000 | serve_segment path/dub 360 seg_00010
  serve https://host.test/s/path/dub/360/seg_00010.ts.jpg.cut </dev/null
  race dub
  verdict zokoanime unknown

  scene no-common-quality
  serve_page sub path/sub
  serve_page dub path/dub
  serve_master path/sub 360
  serve_master path/dub 1080
  audio a 70000 | serve_segment path/sub 360 seg_00010
  audio a 70000 | serve_segment path/dub 1080 seg_00010
  race dub
  verdict zokoanime unknown

  two_voice_scene other-segment-name
  serve_playlist path/sub 360 seg_ 20
  serve_playlist path/dub 360 seg_ 20
  audio a 70000 | serve_segment path/sub 360 seg_10
  audio a 70000 | serve_segment path/dub 360 seg_10
  race dub
  verdict zokoanime same

  two_voice_scene short-episode
  serve_playlist path/sub 360 seg_0000 6
  serve_playlist path/dub 360 seg_0000 8
  audio a 70000 | serve_segment path/sub 360 seg_00003
  audio b 70000 | serve_segment path/dub 360 seg_00003
  race dub
  verdict zokoanime different

  two_voice_scene nothing-to-compare
  race dub
  verdict zokoanime unknown

  for language in en eng en-US; do
  	scene "tagged-$language"
  	serve_page sub path/sub
  	serve_page dub path/dub
  	serve_master path/sub 360
  	serve_tagged_master path/dub ja "$language"
  	race dub
  	verdict zokoanime english
  	expect link "https://host.test/p/path/dub/master.m3u8?v=1&x=2" "$(entry_line zokoanime-dub 1)"
  	expect language en,eng "$(entry_line zokoanime-dub 3)"
  done

  scene tagged-without-english
  serve_page sub path/sub
  serve_page dub path/dub
  serve_master path/sub 360
  serve_tagged_master path/dub ja fr
  race dub
  verdict zokoanime none
  expect_no_stream zokoanime-dub

  scene no-dub-page
  serve_page sub path/sub
  serve_master path/sub 360
  race dub
  verdict zokoanime none
  expect_no_stream zokoanime-dub

  two_voice_scene no-sub-page
  rm "$FAKE_CURL_DIR"/*_1_sub
  audio a 70000 | serve_segment path/dub 360 seg_00010
  serve https://host.test/s/path/dub/360/seg_00010.ts.jpg.delay <<<4
  race dub &
  sleep 2
  verdict zokoanime unknown
  wait "$!"

  two_voice_scene held-segment
  audio a 70000 | serve_segment path/sub 360 seg_00010
  audio a 70000 | serve_segment path/dub 360 seg_00010
  serve https://host.test/s/path/dub/360/seg_00010.ts.jpg.delay <<<4
  race dub &
  sleep 2
  [[ -s $directory/zokoanime-dub.entry ]] || fail "entry held by its segment"
  [[ ! -f $directory/zokoanime.verdict ]] || fail "verdict before its segment"
  wait "$!"
  verdict zokoanime same
''
