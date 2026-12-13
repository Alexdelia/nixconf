function pretty_rate_limit() {
	local used_percent="$1"
	local reset_at="$2"
	local scope_total_ms="$3"
	local dynamic="${4:-false}"

	if [[ -z $used_percent || $used_percent == "null" ]]; then
		return
	fi

	local s=""

	if [[ -z $reset_at || $reset_at == "null" ]]; then
		out_3+=("$(printf '%.2g' "$used_percent")\033[2m%\033[0m")
		return
	fi

	local used_display
	used_display="$(printf '%.2g' "$used_percent")"
	local reset_in_ms=$(((reset_at - $(date +%s)) * 1000))
	local passed_ms=$((scope_total_ms - reset_in_ms))
	local linear_percent=$((passed_ms * 100 / scope_total_ms))

	local linear_percent_s="\033[0m$linear_percent\033[2m%\033[0m"

	if ((linear_percent < used_percent)); then
		if [ "$dynamic" = true ] && (($(printf '%.0f' "$used_percent") <= 5)); then
			return
		fi
		s+="\033[31m$used_display\033[2m%\033[0m\033[2m|\033[0m$linear_percent_s \033[0m$(human_readable_ms "$reset_in_ms")\033[0m"
	else
		if [ "$dynamic" = true ]; then
			return
		fi
		s+="$used_display\033[0m\033[2m%|\033[0m$linear_percent_s"
	fi

	out_3+=("$s")
}
