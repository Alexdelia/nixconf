''
  expect "padded iv" 57303b3237546f6155706c5f50252763 "$hd1_iv"

  track='{"file":"https://cdn.test/thumbnail.vtt","label":"English","kind":"thumbnails"},{"file":"https://cdn.test/fr.vtt","label":"French","kind":"captions"},{"file":"https://cdn.test/en.vtt?v=1&x=2","label":"English","kind":"captions"}'

  scene hd1-different
  serve_hd1 "$track"
  audio a 70000 | serve https://cdn.test/sub/seg-10.jpg
  audio b 70000 | serve https://cdn.test/dub/seg-10.jpg
  race dub
  verdict hd1 different
  expect link https://cdn.test/dub/master.m3u8 "$(entry_line hd1-dub 1)"
  expect referrer https://megaplay.buzz/ "$(entry_line hd1-dub 2)"
  expect language "" "$(entry_line hd1-dub 3)"
  expect subtitle "https://cdn.test/en.vtt?v=1&x=2" "$(entry_line hd1-dub 4)"

  scene hd1-same
  serve_hd1 ""
  audio a 70000 | serve https://cdn.test/sub/seg-10.jpg
  audio a 70000 | serve https://cdn.test/dub/seg-10.jpg
  race dub
  verdict hd1 same
  expect subtitle "" "$(entry_line hd1-dub 4)"

  scene hd1-absolute-segment
  serve_hd1 "" https://other.test/x/
  audio a 70000 | serve https://other.test/x/seg-10.jpg
  race dub
  verdict hd1 same

  scene hd1-playlist-from-master
  for voice in sub dub; do
  	serve_hd1_link "$voice" "$([[ $voice == sub ]] && echo 11 || echo 22)" "https://cdn.test/$voice/master.m3u8"
  	serve_hd1_master "$voice" other.m3u8
  	serve_hd1_playlist "$voice" other.m3u8 part- 6
  done
  audio a 70000 | serve https://cdn.test/sub/part-3.jpg
  audio b 70000 | serve https://cdn.test/dub/part-3.jpg
  race dub
  verdict hd1 different

  scene hd1-no-sub
  serve_hd1_link dub 22 https://cdn.test/dub/master.m3u8
  serve_hd1_master dub index-f1-v1-a1.m3u8
  race dub
  verdict hd1 unknown
  expect link https://cdn.test/dub/master.m3u8 "$(entry_line hd1-dub 1)"

  scene hd1-master-missing
  serve_hd1_link dub 22 https://cdn.test/dub/master.m3u8
  race dub
  verdict hd1 none

  expect_no_hd1() {
  	race dub || fail "race failed"
  	verdict hd1 none
  	expect_no_stream hd1-dub
  }

  scene hd1-page-missing
  expect_no_hd1

  scene hd1-page-without-id
  serve "$megaplay/mal/48849/1/dub" <<<"<html></html>"
  expect_no_hd1

  scene hd1-source-missing
  printf 'data-id="22"' | serve "$megaplay/mal/48849/1/dub"
  expect_no_hd1

  scene hd1-source-without-link
  printf 'data-id="22"' | serve "$megaplay/mal/48849/1/dub"
  printf '{"error":"x"}' | serve "$megaplay/getSources?id=22"
  expect_no_hd1

  scene hd1-other-key
  hd1_key=''${hd1_key/6/7}
  serve_hd1_link dub 22 https://cdn.test/dub/master.m3u8
  expect_no_hd1
''
