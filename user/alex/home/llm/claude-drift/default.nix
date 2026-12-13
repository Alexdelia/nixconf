{
  pkgs,
  settings,
  settingsPath,
}:
let
  baseline = pkgs.writeText "claude-drift-baseline.json" (builtins.toJSON settings);
in
pkgs.writeShellApplication {
  name = "claude-drift";
  runtimeInputs = with pkgs; [
    coreutils
    jaq
  ];
  inheritPath = false;
  text = ''
    live=''${1:-${settingsPath}}
    state_dir=''${XDG_STATE_HOME:-$HOME/.local/state}
    state_file=$state_dir/claude-drift.txt

    if [[ ! -r $live ]]; then
    	finding="missing $live"
    elif ! finding=$(jaq -n -r -f ${./compare.jq} --slurpfile declared ${baseline} --slurpfile live "$live" 2>/dev/null); then
    	finding="invalid $live"
    fi

    if (( $# == 0 )); then
    	mkdir -p "$state_dir"

    	if [[ -n $finding ]]; then
    		printf '%s\n' "$finding" | tee "$state_file"
    	else
    		: > "$state_file"
    	fi
    elif [[ -n $finding ]]; then
    	printf '%s\n' "$finding"
    fi
  '';
}
