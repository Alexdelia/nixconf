CONTEXT_ICON=$''
CONTEXT_GRADIENT_START_K=200
CONTEXT_GRADIENT_END_K=400

function context_color() {
	local k="$1"
	if [[ -z $k || $k == "null" ]] || ((k <= CONTEXT_GRADIENT_START_K)); then
		return
	fi
	((k > CONTEXT_GRADIENT_END_K)) && k=$CONTEXT_GRADIENT_END_K
	local span=$((CONTEXT_GRADIENT_END_K - CONTEXT_GRADIENT_START_K))
	local fade=$((255 - (k - CONTEXT_GRADIENT_START_K) * 255 / span))
	printf '\\033[38;2;255;%d;%dm' "$fade" "$fade"
	return 0
}

function context_icon_color() {
	local gradient_color="$1"
	if [ "$prompt_cache_state" = cold ]; then
		printf '\\033[38;2;0;200;255m'
	elif [ -n "$gradient_color" ]; then
		printf '%s' "$gradient_color"
	else
		printf '\\033[2m'
	fi
	return 0
}
