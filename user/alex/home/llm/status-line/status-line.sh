#!/usr/bin/env bash

input=$(cat)

JQ='jaq'
if ! command -v "$JQ" &>/dev/null; then
	JQ='jq'
fi

read -r \
	model_id \
	effort_level \
	fast_mode \
	thinking \
	session_cost_usd \
	session_duration_ms \
	session_api_duration_ms \
	session_line_added \
	session_line_removed \
	session_context_window_used_percent \
	session_context_window_used_k_token \
	prompt_cache_state \
	prompt_cache_hit_percent \
	prompt_cache_miss_count \
	small_scope_rate_limit_used_percent \
	small_scope_rate_limit_reset_at \
	weekly_rate_limit_used_percent \
	weekly_rate_limit_reset_at \
	<<<"$(
		"$JQ" -r \
			'[
.model.id // "unknown model",
.effort.level // "null",
(if .fast_mode == true then "fast" else "slow" end),
(if .thinking.enabled == false then "off" else "on" end),
.cost.total_cost_usd // "null",
.cost.total_duration_ms // "null",
.cost.total_api_duration_ms // "null",
.cost.total_lines_added // "null",
.cost.total_lines_removed // "null",
.context_window.used_percentage // "null",
(.context_window.current_usage | if . then (.input_tokens + .cache_creation_input_tokens + .cache_read_input_tokens) / 1000 | round else "null" end),
(if .prompt_cache.warm == false then "cold" else "warm" end),
(if .prompt_cache.hit_ratio then .prompt_cache.hit_ratio * 100 | round else "null" end),
.prompt_cache.misses // 0,
.rate_limits.five_hour.used_percentage // "null",
.rate_limits.five_hour.resets_at // "null",
.rate_limits.seven_day.used_percentage // "null",
.rate_limits.seven_day.resets_at // "null"
]|join(" ")' \
			<<<"$input"
	)"

current_dir="$("$JQ" -r '.workspace.current_dir // .cwd // empty' <<<"$input")"
current_dir="${current_dir:-$PWD}"
if [ "$current_dir" = "$HOME" ]; then
	current_dir_name='~'
else
	current_dir_name="${current_dir##*/}"
fi

function repo_name() {
	local common
	common="$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" || return
	case "${common##*/}" in
	.bare | .git) common="${common%/*}" ;;
	esac
	common="${common##*/}"
	printf '%s' "${common%.git}"
}

function remote_branch_suffix() {
	local branch_name="$1"
	local remote_branch_name
	remote_branch_name="$(git for-each-ref --format='%(upstream:lstrip=3)' "refs/heads/$branch_name" 2>/dev/null)" || return
	if [[ -n $remote_branch_name && $remote_branch_name != "$branch_name" ]]; then
		printf ':%s' "$remote_branch_name"
	fi
}

GIT_COLOR='\033[2;38;2;232;78;49m'
COMMIT_COLOR='\033[2;3;38;2;232;78;49m'

function git_segment() {
	local repo
	repo="$(repo_name)" || return
	[ -n "$repo" ] || return
	local segment="${GIT_COLOR}${repo}\033[0m"
	local branch_name
	if branch_name="$(git symbolic-ref --quiet --short HEAD 2>/dev/null)"; then
		segment+="\033[2m/\033[0m${GIT_COLOR}${branch_name}$(remote_branch_suffix "$branch_name")\033[0m"
	else
		segment+=" ${COMMIT_COLOR}$(git rev-parse --short=7 HEAD 2>/dev/null)\033[0m"
	fi
	printf '%s' "$segment"
}

out_1=()

out_1+=("\033[2;38;2;175;130;237m${current_dir_name}\033[0m")
git_part="$(git_segment)"
if [ -n "$git_part" ]; then
	out_1+=("$git_part")
fi

if [[ $model_id =~ (opus|sonnet|haiku|fable)-([0-9]+)(-([0-9]+))? ]]; then
	family="${BASH_REMATCH[1]:0:1}"
	major="${BASH_REMATCH[2]}"
	minor="${BASH_REMATCH[4]}"
	if [[ -n $minor ]]; then
		out_1+=("${family}${major}.${minor}")
	else
		out_1+=("${family}${major}")
	fi
else
	out_1+=("$model_id")
fi

out_1+=("\033[2m$effort_level\033[0m")

if [ "$fast_mode" = fast ]; then
	out_1+=("\033[38;2;255;120;0mfast\033[0m")
fi

if [ "$thinking" = off ]; then
	out_1+=("\033[2;31mno-think\033[0m")
fi

CAVEMAN_FLAG="$HOME/.claude/.caveman-active"
if [ -f "$CAVEMAN_FLAG" ]; then
	mode="$(<"$CAVEMAN_FLAG")"
	case "$mode" in
	"lite")
		out_1+=("\033[2;36m🪨\033[0m")
		;;
	"full")
		out_1+=("\033[2;32m🪨\033[0m")
		;;
	"ultra")
		out_1+=("\033[2;35m🪨\033[0m")
		;;
	*)
		out_1+=("\033[2m🪨${mode}\033[0m")
		;;
	esac
fi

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

out_2=()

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
}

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

out_3=()

function pretty_rate_limit() {
	local used_percent
	used_percent="$(printf '%.2g' "$1")"
	local reset_at="$2"
	local scope_total_ms="$3"
	local dynamic="${4:-false}"

	if [[ -z $used_percent || $used_percent == "null" ]]; then
		return
	fi

	local s=""

	if [[ -z $reset_at || $reset_at == "null" ]]; then
		out_3+=("$s$used_percent\033[2m%\033[0m")
		return
	fi

	local reset_in_ms=$(((reset_at - $(date +%s)) * 1000))
	local passed_ms=$((scope_total_ms - reset_in_ms))
	local linear_percent=$((passed_ms * 100 / scope_total_ms))

	local linear_percent_s="\033[0m$linear_percent\033[2m%\033[0m"

	if ((linear_percent < used_percent)); then
		if [ "$dynamic" = true ] && (($(printf '%.0f' "$used_percent") <= 5)); then
			return
		fi
		s+="\033[31m$used_percent\033[2m%\033[0m\033[2m|\033[0m$linear_percent_s \033[0m$(human_readable_ms "$reset_in_ms")\033[0m"
	else
		if [ "$dynamic" = true ]; then
			return
		fi
		s+="$used_percent\033[0m\033[2m%|\033[0m$linear_percent_s"
	fi

	out_3+=("$s")
}

pretty_rate_limit \
	"$weekly_rate_limit_used_percent" \
	"$weekly_rate_limit_reset_at" \
	"$((7 * 24 * 60 * 60 * 1000))"
pretty_rate_limit \
	"$small_scope_rate_limit_used_percent" \
	"$small_scope_rate_limit_reset_at" \
	"$((5 * 60 * 60 * 1000))" \
	true

IFS=' '
printf '%b\n%b\n%b\n' "${out_1[*]}" "${out_2[*]}" "${out_3[*]}"
