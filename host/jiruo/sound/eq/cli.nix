{ pkgs }:
pkgs.writeShellApplication {
  name = "eq";
  runtimeInputs = with pkgs; [
    jaq
    pipewire
  ];
  excludeShellChecks = [ "SC2016" ];
  text = ''
    if [ $# -eq 0 ]; then
    	pw-dump | jaq -r '.[] | select(.info.props."media.class"? == "Audio/Sink") | .info.props."node.nick" // empty'
    	exit 0
    fi

    sink="$1"
    shift

    node="$(pw-dump | jaq -r --arg sink "$sink" 'first(.[] | select(.info.props."media.class"? == "Audio/Sink") | select(.info.props."node.nick" // "" | ascii_downcase | contains($sink | ascii_downcase)) | "\(.id) \(.info.state)")')"
    if [ -z "$node" ]; then
    	echo "no sink $sink" >&2
    	exit 1
    fi
    read -r id state <<<"$node"

    if [ $# -eq 0 ]; then
    	pw-dump "$id" | jaq -r --argjson id "$id" '.[] | select(.id == $id) | .info.params.Props[]? | .params? // empty | . as $p | range(0; length; 2) | select($p[.] | test(":(Freq|Q|Gain)$")) | "\($p[.]) \($p[. + 1])"'
    	exit 0
    fi

    if [ $(($# % 2)) -ne 0 ]; then
    	echo "usage: eq <sink> [<band>:<Freq|Q|Gain> <value>]..." >&2
    	exit 1
    fi

    if [ "$state" != running ]; then
    	echo "$sink idle, play audio first" >&2
    	exit 1
    fi

    param=""
    while [ $# -ge 2 ]; do
    	param="$param \"$1\" $2"
    	shift 2
    done

    pw-cli set-param "$id" Props "{ params = [$param ] }" >/dev/null
  '';
}
