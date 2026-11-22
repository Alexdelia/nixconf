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
    	pw-dump | jaq -r '.[] | .info.props."node.name"? // empty | select(startswith("eq_input.")) | ltrimstr("eq_input.")'
    	exit 0
    fi

    sink="$1"
    shift

    node="$(pw-dump | jaq -r --arg name "eq_input.$sink" 'first(.[] | select(.info.props."node.name"? == $name) | "\(.id) \(.info.state)")')"
    if [ -z "$node" ]; then
    	echo "no eq $sink" >&2
    	exit 1
    fi
    read -r id state <<<"$node"

    if [ $# -eq 0 ]; then
    	pw-dump "$id" | jaq -r '.[0].info.params.Props[]? | .params? // empty | . as $p | range(0; length; 2) | select($p[.] | test(":(Freq|Q|Gain)$")) | "\($p[.]) \($p[. + 1])"'
    	exit 0
    fi

    if [ "$state" != running ]; then
    	echo "eq $sink idle, play audio first" >&2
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
