''
  subtitle='{"label":"English","src":"https://host.test/en.vtt?v=1&x=2"}'

  jerry_scene real-dub
  serve_voice sub a
  serve_voice dub b "$subtitle"
  play --search
  expect_option https://host.test/p/1/dub/1080/index.m3u8
  expect_option --referrer=https://zokoanime.video/
  expect_option "--sub-file=https://host.test/en.vtt?v=1&x=2"
  expect_no_option --alang
  expect_no_voice_notification

  jerry_scene tagged-dub
  serve_voice sub a
  serve_voice dub b
  serve_tagged_master 1/dub ja en
  play --search
  expect_option "https://host.test/p/1/dub/master.m3u8?v=1&x=2"
  expect_option --alang=en,eng
  expect_no_option --sub-file
  expect_no_voice_notification

  jerry_scene hd1-dub
  serve_voice sub a
  serve_voice dub a
  serve_hd1 '{"file":"https://cdn.test/en.vtt?v=1&x=2","label":"English","kind":"captions"}'
  audio a 70000 | serve https://cdn.test/sub/seg-10.jpg
  audio b 70000 | serve https://cdn.test/dub/seg-10.jpg
  play --search
  expect_option https://cdn.test/dub/master.m3u8
  expect_option --referrer=https://megaplay.buzz/
  expect_option "--sub-file=https://cdn.test/en.vtt?v=1&x=2"
  expect_no_voice_notification

  jerry_scene same-audio
  serve_voice sub a
  serve_voice dub a
  play --search
  expect_option https://host.test/p/1/dub/1080/index.m3u8
  expect_notification "dub has the same audio as original"
  expect "saved voice" "$(printf '100\tdub')" "$(<"$HOME/.local/share/jerry/voice")"

  jerry_scene no-dub
  serve_voice sub a
  play --search
  expect_option https://host.test/p/1/sub/1080/index.m3u8
  expect_notification "no english dub, playing original"
  expect "saved voice" "$(printf '100\tdub')" "$(<"$HOME/.local/share/jerry/voice")"

  jerry_scene no-dub-tagged-original
  serve_voice sub a
  serve_tagged_master 1/sub ja en
  play --search
  expect_option --alang=ja,zh,ko

  jerry_scene check-timed-out
  serve_voice sub a
  serve_voice dub a
  serve_late "$megaplay/mal/48849/1/dub" 30 </dev/null
  play --search
  expect_option https://host.test/p/1/dub/1080/index.m3u8
  expect_notification "dub check timed out"

  jerry_scene no-stream
  play --search
  expect_play_count 0
  expect_notification "no stream found"

  jerry_scene original-voice
  desktop voice original
  serve_voice sub a "$subtitle"
  play --search
  expect_option https://host.test/p/1/sub/1080/index.m3u8
  expect_option "--sub-file=https://host.test/en.vtt?v=1&x=2"
  expect_no_voice_notification
  if rg '/dub|megaplay' "$FAKE_CURL_DIR/log"; then fail "original voice asked for a dub"; fi

  jerry_scene original-voice-without-stream
  desktop voice original
  play --search
  expect_play_count 0
  expect_notification "no stream found"

  jerry_scene next-episode
  serve_voice sub a "$subtitle"
  serve_voice dub b "$subtitle"
  episode=2
  serve_voice sub a
  serve_voice dub b
  desktop position 92
  play --search
  expect_play_count 2
  expect_option https://host.test/p/2/dub/1080/index.m3u8
  expect_no_option --sub-file
  expect "progress update" 2 "$(rg -c SaveMediaListEntry "$FAKE_CURL_DIR/body")"
  expect_notification "no stream found"

  jerry_scene shared-directory-removed
  serve_voice sub a
  serve_voice dub b
  serve "$zokoanime/48849/1/dub.delay" <<<1
  { sleep 0.8 && rm -rf /tmp/jerry; } &
  play --search
  expect_option https://host.test/p/1/dub/1080/index.m3u8
''
