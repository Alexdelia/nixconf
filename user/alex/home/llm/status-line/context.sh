function human_readable_ms() {
	local total_ms="$1"
	local s="$((total_ms / 1000))"

	if ((s >= 3600)); then
		local h="$((s / 3600))"
		if ((h >= 24)); then
			local d="$((h / 24))"
			h="$((h % 24))"
			printf "%d\033[2md\033[0m%d\033[2mh\033[0m" "$d" "$h"
		else
			local m="$(((s % 3600) / 60))"
			printf "%d\033[2mh\033[0m%d\033[2mm" "$h" "$m"
		fi
	elif ((s >= 60)); then
		local m="$((s / 60))"
		s="$((s % 60))"
		printf "%d\033[2mm\033[0m%d\033[2ms\033[0m" "$m" "$s"
	elif ((s >= 1)); then
		printf "%d\033[2ms\033[0m" "$s"
	else
		local ms="$((total_ms % 1000))"
		printf "%d\033[2mms\033[0m" "$ms"
	fi
}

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
