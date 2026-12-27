{ lib }:
let
  hd1 = import ../source/hd1.nix { inherit lib; };
in
''
  megaplay=https://megaplay.buzz/stream
  hd1_key=${hd1.key}
  hd1_iv=${hd1.iv}

  serve_hd1_link() {
  	local voice=$1 id=$2 link=$3 track=''${4:-} encoded
  	printf '<div class="fix-area" data-id="%s"></div>' "$id" | serve "$megaplay/mal/$title_id/$episode/$voice"
  	encoded=$(printf '{"file":"%s"}' "$link" |
  		openssl enc -aes-256-cbc -K "$hd1_key" -iv "$hd1_iv" | base64 -w0 | tr '+/' '-_' | tr -d '=')
  	printf '{"enc":"%s","tracks":[%s]}' "$encoded" "$track" | serve "$megaplay/getSources?id=$id"
  }

  serve_hd1_playlist() {
  	local voice=$1 name=$2 prefix=$3 count=$4 index
  	for ((index = 0; index < count; index++)); do
  		printf '#EXTINF:5.0,\n%s%d.jpg\n' "$prefix" "$index"
  	done | serve "https://cdn.test/$voice/$name"
  }

  serve_hd1_master() {
  	printf '#EXTM3U\n#EXT-X-STREAM-INF:BANDWIDTH=1,RESOLUTION=1920x1080\n%s\n' "$2" |
  		serve "https://cdn.test/$1/master.m3u8"
  }

  serve_hd1() {
  	local voice
  	for voice in sub dub; do
  		serve_hd1_link "$voice" "$([[ $voice == sub ]] && echo 11 || echo 22)" "https://cdn.test/$voice/master.m3u8" "$1"
  		serve_hd1_playlist "$voice" index-f1-v1-a1.m3u8 "''${2:-}seg-" 20
  	done
  }
''
