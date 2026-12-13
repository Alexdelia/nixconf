out_2=()

CONTEXT_ICON=$''
CONTEXT_GRADIENT_START_K=200
CONTEXT_GRADIENT_END_K=400

has_percent=false
[[ -n $session_context_window_used_percent && $session_context_window_used_percent != "null" ]] && has_percent=true
has_k_token=false
[[ -n $session_context_window_used_k_token && $session_context_window_used_k_token != "null" ]] && has_k_token=true

if [ "$has_percent" = true ] || [ "$has_k_token" = true ]; then
	color="$(context_color "$session_context_window_used_k_token")"
	s="$(context_icon_color "$color")${CONTEXT_ICON} \033[0m"
	if [ "$has_k_token" = true ]; then
		s+="${color}${session_context_window_used_k_token}\033[2mk\033[0m "
	fi
	if [ "$has_percent" = true ]; then
		s+="${color}$(printf '%.2g' "$session_context_window_used_percent")\033[2m%\033[0m"
	fi
	out_2+=("$s")
fi

if [[ -n $prompt_cache_hit_percent && $prompt_cache_hit_percent != "null" ]]; then
	s="\033[2mcache \033[0m${prompt_cache_hit_percent}\033[2m%\033[0m"
	if ((prompt_cache_miss_count > 0)); then
		s+=" ${prompt_cache_miss_count}\033[2m⨯\033[0m"
	fi
	out_2+=("$s")
fi

if [[ -n $session_duration_ms && $session_duration_ms != "null" ]]; then
	s="$(human_readable_ms "$session_duration_ms")"
	if [[ -n $session_api_duration_ms && $session_api_duration_ms != "null" && $session_api_duration_ms -gt 0 ]]; then
		out_2+=("$s\033[2m(\033[0m$(human_readable_ms "$session_api_duration_ms")\033[2m)\033[0m")
	else
		out_2+=("$s")
	fi
fi

if [[ -n $session_cost_usd && $session_cost_usd != "null" && "$(printf '%.2f' "$session_cost_usd")" != "0.00" ]]; then
	out_2+=("$(printf "%.2f" "$session_cost_usd")\033[2m$\033[0m")
fi

s=""
if [[ -n $session_line_added && $session_line_added != "null" && $session_line_added -gt 0 ]]; then
	s+="\033[2;32m+${session_line_added}\033[0m"
fi
if [[ -n $session_line_removed && $session_line_removed != "null" && $session_line_removed -gt 0 ]]; then
	s+="\033[2;31m-${session_line_removed}\033[0m"
fi
if [ -n "$s" ]; then
	out_2+=("$s")
fi
