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
.model.id // "unknown",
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

GIT_COLOR='\033[2;38;2;232;78;49m'
COMMIT_COLOR='\033[2;3;38;2;232;78;49m'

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
