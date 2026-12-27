{ pkgs }:
''
  scene decoder
  golden="FFYSGRYPX08KERBdBQtAWwBFAUgWGU0VS1VZXA4HFQ4HAwheF11GUA=="
  (
  	source ${pkgs.writeText "zokoanime.sh" (import ../zokoanime.nix)}
  	expect "golden page" '{"src":"https://a.test/p/x/master.m3u8"}' "$(zokoanime_decode "$golden")"
  )

  scene original-voice
  serve_page sub path/sub '{"label":"French","src":"https://host.test/fr.vtt"},{"label":"English - CC","src":"https://host.test/en.vtt?v=1&x=2"},{"label":"English 2","src":"https://host.test/en-2.vtt"}'
  serve_master path/sub 360 1080 720
  race sub
  expect link https://host.test/p/path/sub/1080/index.m3u8 "$(entry_line zokoanime-sub 1)"
  expect referrer https://zokoanime.video/ "$(entry_line zokoanime-sub 2)"
  expect language "" "$(entry_line zokoanime-sub 3)"
  expect subtitle "https://host.test/en.vtt?v=1&x=2" "$(entry_line zokoanime-sub 4)"
  [[ -f $directory/end ]] || fail "race end not published"
  if rg -q '/dub|megaplay' "$FAKE_CURL_DIR/log"; then fail "original voice asked for a dub"; fi

  for case in 720:720 480:1080 worst:360 best:1080; do
  	scene "quality-''${case%:*}"
  	serve_page sub path/sub
  	serve_master path/sub 360 1080 720
  	race sub "''${case%:*}"
  	expect link "https://host.test/p/path/sub/''${case#*:}/index.m3u8" "$(entry_line zokoanime-sub 1)"
  	expect subtitle "" "$(entry_line zokoanime-sub 4)"
  done

  scene tagged-original-voice
  serve_page sub path/sub
  serve_tagged_master path/sub ja en
  race sub
  expect link "https://host.test/p/path/sub/master.m3u8?v=1&x=2" "$(entry_line zokoanime-sub 1)"
  expect language ja,zh,ko "$(entry_line zokoanime-sub 3)"

  scene page-missing
  race sub
  expect_no_stream zokoanime-sub

  scene page-without-blob
  serve "$zokoanime/48849/1/sub" <<<"<html></html>"
  race sub
  expect_no_stream zokoanime-sub

  scene page-with-garbage
  serve "$zokoanime/48849/1/sub" <<<'<script>window.__P="AAAAAAAAAAAAA"</script>'
  race sub
  expect_no_stream zokoanime-sub

  scene master-missing
  serve_page sub path/sub
  race sub
  expect_no_stream zokoanime-sub
''
