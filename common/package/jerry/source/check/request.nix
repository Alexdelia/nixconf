''
  scene stalled-connection
  serve_page sub path/sub
  serve_master path/sub 1080
  serve "$zokoanime/48849/1/sub.stall" </dev/null
  race sub
  expect link https://host.test/p/path/sub/1080/index.m3u8 "$(entry_line zokoanime-sub 1)"

  scene silent-server
  serve_page sub path/sub
  serve "$zokoanime/48849/1/sub.silent" </dev/null
  race sub
  expect_no_stream zokoanime-sub
  expect "request count" 1 "$(rg -c /48849/1/sub "$FAKE_CURL_DIR/log")"
''
