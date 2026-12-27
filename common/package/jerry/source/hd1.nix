{ lib }:
let
  # hd-1 link not decoded: recheck SOURCE_ENC_KEY and SOURCE_ENC_IV in https://megaplay.buzz/lib/e1-player.min.js
  sourceKey = "i?LMTAx0Q6,:}50U";
  sourceIv = "W0;27ToaUpl_P%'c";

  hexByte =
    character:
    character
    |> lib.strings.charToInt
    |> lib.toHexString
    |> lib.toLower
    |> lib.fixedWidthString 2 "0";
  hex = text: lib.concatMapStrings hexByte (lib.stringToCharacters text);
  padRight = width: text: text + lib.fixedWidthString (width - lib.stringLength text) "0" "";

  key = padRight 64 (hex sourceKey);
  iv = padRight 32 (hex sourceIv);
in
{
  inherit key iv;

  text = ''
    hd1_referrer=https://megaplay.buzz/
    hd1_page_referrer=https://hianime.fm/

    hd1_decrypt() {
    	local encoded=$1
    	encoded=''${encoded//-/+}
    	encoded=''${encoded//_//}
    	while ((''${#encoded} % 4)); do
    		encoded+="="
    	done
    	base64 -d <<<"$encoded" | openssl enc -d -aes-256-cbc -K ${key} -iv ${iv} 2>/dev/null | tr -d '\0'
    }

    hd1_link() {
    	local voice=$1 page answer text
    	local id_pattern='data-id="([0-9]+)"' encoded_pattern='"enc":"([A-Za-z0-9_-]+)"' link_pattern='"file":"(https://[^"]+)"'
    	page=$(request -e "$hd1_page_referrer" "''${hd1_referrer}stream/mal/$mal_id/$episode/$voice") || true
    	[[ $page =~ $id_pattern ]] || return 0
    	answer=$(request -e "$hd1_referrer" -H "X-Requested-With: XMLHttpRequest" \
    		"''${hd1_referrer}stream/getSources?id=''${BASH_REMATCH[1]}") || true
    	printf '%s' "$answer" >"$directory/work/hd1-$voice.answer"
    	[[ $answer =~ $encoded_pattern ]] || return 0
    	text=$(hd1_decrypt "''${BASH_REMATCH[1]}") || true
    	text=''${text//\\\//\/}
    	[[ $text =~ $link_pattern ]] || return 0
    	printf '%s\n' "''${BASH_REMATCH[1]}"
    }

    hd1_subtitle() {
    	jaq -r --arg language "$subs_language" \
    		'first(.tracks[]? | select(.kind == "captions") | select((.label // "")[1:] | startswith($language)) | .file) // ""' \
    		"$directory/work/hd1-dub.answer" 2>/dev/null || true
    }

    hd1_sample() {
    	local voice=$1 playlist segment
    	playlist=$(resolve_address "$2" index-f1-v1-a1.m3u8)
    	segment=$(segment_list "$playlist" "$hd1_referrer" | sed -n 11p)
    	[[ -z $segment ]] || request_sample "hd1-$voice" "$hd1_referrer" main "$(resolve_address "$playlist" "$segment")"
    }

    hd1_entry() {
    	local voice=$1 link
    	link=$(hd1_link "$voice")
    	if [[ $voice == dub && -z $link ]]; then
    		publish hd1.verdict <<<none
    		publish_no_stream hd1-dub
    	fi
    	[[ -n $link ]] || return 0
    	printf '%s\n' "$link" >"$directory/work/hd1-$voice.address"
    	if [[ $voice == dub ]]; then
    		publish_stream hd1-dub "$link" "$hd1_referrer" "" "$(hd1_subtitle)"
    	fi
    	hd1_sample "$voice" "$link"
    }

    hd1_race() {
    	local result
    	hd1_entry sub &
    	hd1_entry dub &
    	wait
    	[[ ! -f $directory/hd1.verdict ]] || return 0
    	result=$(compare_voice hd1 "$hd1_referrer")
    	if [[ $result == unknown && ! -s $directory/work/hd1-dub.master ]]; then
    		result=none
    	fi
    	publish hd1.verdict <<<"$result"
    }
  '';
}
