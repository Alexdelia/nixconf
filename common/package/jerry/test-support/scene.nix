''
  zokoanime=https://zokoanime.video/stream/mal

  fail() {
  	printf 'FAIL %s: %s\n' "$scene" "$1" >&2
  	exit 1
  }

  expect() {
  	[[ $2 == "$3" ]] || fail "$1: expected '$2', got '$3'"
  }

  scene() {
  	scene=$1
  	title_id=48849 episode=1
  	export FAKE_CURL_DIR="$PWD/$scene/answer"
  	directory="$PWD/$scene/race"
  	mkdir -p "$FAKE_CURL_DIR" "$directory"
  	touch "$FAKE_CURL_DIR/log"
  	printf 'scene %s\n' "$scene"
  }

  serve() {
  	local name=''${1#https://}
  	cat >"$FAKE_CURL_DIR/''${name//[^A-Za-z0-9.-]/_}"
  }

  serve_late() {
  	serve "$1"
  	serve "$1.delay" <<<"$2"
  }

  encode_page() {
  	local key="otaku-embed-v1" index byte key_byte octal=""
  	for ((index = 0; index < ''${#1}; index++)); do
  		printf -v byte '%d' "'""''${1:index:1}"
  		printf -v key_byte '%d' "'""''${key:index % 14:1}"
  		printf -v octal '%s\\0%03o' "$octal" $((byte ^ key_byte))
  	done
  	printf '<script>window.__P="%s"</script>' "$(printf '%b' "$octal" | base64 -w0)"
  }

  serve_page() {
  	local voice=$1 path=$2 track=''${3:-}
  	encode_page '{"download_url":"","src":"https://host.test/p/'"$path"'/master.m3u8?v=1&x=2","subtitles":['"$track"'],"chapters":[]}' |
  		serve "$zokoanime/$title_id/$episode/$voice"
  }

  serve_master() {
  	local path=$1 height
  	shift
  	{
  		printf '#EXTM3U\n'
  		for height in "$@"; do
  			printf '#EXT-X-STREAM-INF:BANDWIDTH=%s000,RESOLUTION=640x%s\n%s/index.m3u8\n' "$height" "$height" "$height"
  		done
  	} | serve "https://host.test/p/$path/master.m3u8?v=1&x=2"
  }

  serve_tagged_master() {
  	local path=$1 language
  	shift
  	{
  		printf '#EXTM3U\n'
  		for language in "$@"; do
  			printf '#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="aud",NAME="x",LANGUAGE="%s",URI="aud/index.m3u8"\n' "$language"
  		done
  		printf '#EXT-X-STREAM-INF:BANDWIDTH=1000,RESOLUTION=1920x1080,AUDIO="aud"\n1080/index.m3u8\n'
  	} | serve "https://host.test/p/$path/master.m3u8?v=1&x=2"
  }

  serve_playlist() {
  	local path=$1 quality=$2 prefix=$3 count=$4 index
  	{
  		printf '#EXTM3U\n'
  		for ((index = 0; index < count; index++)); do
  			printf '#EXTINF:5.0,\nhttps://host.test/s/%s/%s/%s%d.ts.jpg\n' "$path" "$quality" "$prefix" "$index"
  		done
  	} | serve "https://host.test/p/$path/$quality/index.m3u8"
  }

  serve_segment() {
  	serve "https://host.test/s/$1/$2/$3.ts.jpg"
  }

  audio() {
  	head -c "$2" /dev/zero | tr '\0' "$1"
  }

  race() {
  	jerry-source race "$directory" 48849 1 "$1" "''${2:-}" nglish
  }

  entry_line() {
  	sed -n "$2p" "$directory/$1.entry"
  }

  expect_no_stream() {
  	[[ -f $directory/$1.entry && ! -s $directory/$1.entry ]] || fail "$1 is not an empty entry"
  }
''
