{ pkgs, opencode }:
pkgs.writeShellApplication {
  name = "run-metrics";
  runtimeInputs = [
    pkgs.findutils
    pkgs.gawk
    pkgs.jaq
    pkgs.uutils-coreutils-noprefix
    opencode
  ];
  excludeShellChecks = [ "SC2016" ];
  text = ''
    export LC_ALL=C TZ=UTC

    usage() {
    	printf 'usage: %s <branch folder> --worktree <path>... [--since <value>]\n' "$0" >&2
    	exit 64
    }

    frontmatter_value() {
    	local key=$1 file=$2 line value in_frontmatter=0
    	while IFS= read -r line; do
    		if [[ $line == --- ]]; then
    			if [[ $in_frontmatter -eq 1 ]]; then
    				return 0
    			fi
    			in_frontmatter=1
    		elif [[ $in_frontmatter -eq 1 && $line == "$key:"* ]]; then
    			value=''${line#"$key:"}
    			value=''${value#"''${value%%[![:space:]]*}"}
    			printf '%s\n' "''${value%"''${value##*[![:space:]]}"}"
    			return 0
    		fi
    	done < "$file"
    }

    is_under() {
    	local path=$1 root=$2
    	[[ $path == "$root" || $path == "$root"/* ]]
    }

    phase_of() {
    	local prompt=$1
    	if [[ $prompt == "phase: retro"* ]]; then
    		printf 'retro'
    	elif [[ $prompt == "phase: review-wave-"* ]]; then
    		prompt=''${prompt#phase: }
    		printf '%s' "''${prompt%% *}"
    	else
    		printf 'build'
    	fi
    }

    timestamp_ms() {
    	LC_ALL=C TZ=UTC gawk -v input="$1" '
    		function to_ms(text,   clean, frac, ms, epoch) {
    			if (text == "") return 0
    			if (text ~ /^[0-9]+$/) return text + 0
    			clean = text
    			sub(/Z$/, "", clean)
    			frac = ""
    			if (match(clean, /[.][0-9]+/)) {
    				frac = substr(clean, RSTART + 1, RLENGTH - 1)
    				clean = substr(clean, 1, RSTART - 1) substr(clean, RSTART + RLENGTH)
    			}
    			ms = substr(frac "000", 1, 3) + 0
    			gsub(/[-T:]/, " ", clean)
    			epoch = mktime(clean)
    			if (epoch < 0 || strftime("%Y %m %d %H %M %S", epoch) != clean) return -1
    			return epoch * 1000 + ms
    		}
    		BEGIN { print to_ms(input) }
    	'
    }

    iso_time_pattern='^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(\.[0-9]+)?Z$'

    iso_time_ms() {
    	local value=$1 ms
    	[[ $value =~ $iso_time_pattern ]] || return 1
    	ms=$(timestamp_ms "$value")
    	[[ $ms =~ ^[0-9]+$ ]] || return 1
    	printf '%s' "$ms"
    }

    parse_since_ms() {
    	local value=$1
    	if [[ $value =~ ^[0-9]+$ ]]; then
    		printf '%s' "$((10#$value))"
    	else
    		iso_time_ms "$value"
    	fi
    }

    wall_between() {
    	local start end
    	start=$(timestamp_ms "$1")
    	end=$(timestamp_ms "$2")
    	if [[ $start -gt 0 && $end -ge $start ]]; then
    		printf '%s' "$((end - start))"
    	else
    		printf '0'
    	fi
    }

    append_record() {
    	local phase=$1 model=$2 input=$3 cache_write=$4 cache_read=$5 output_tokens=$6 cost=$7 wall_ms=$8 turns=$9 denials=''${10}
    	record_list+=("$(
    		jaq -n -c \
    			--arg phase "$phase" \
    			--arg model "$model" \
    			--argjson input "$input" \
    			--argjson cache_write "$cache_write" \
    			--argjson cache_read "$cache_read" \
    			--argjson output_tokens "$output_tokens" \
    			--argjson cost "$cost" \
    			--argjson wall_ms "$wall_ms" \
    			--argjson turns "$turns" \
    			--argjson denials "$denials" \
    			'{phase: $phase, model: $model, input: $input, cache_write: $cache_write, cache_read: $cache_read, output: $output_tokens, cost: $cost, wall_ms: $wall_ms, turns: $turns, denials: $denials}'
    	)")
    }

    folder=
    worktree_list=()
    record_list=()
    since_ms=0
    since_set=0
    while [[ $# -gt 0 ]]; do
    	case $1 in
    		--worktree)
    			[[ $# -ge 2 && -n $2 ]] || usage
    			worktree_list+=("''${2%/}")
    			shift 2
    			;;
    		--since)
    			[[ $# -ge 2 && -n $2 ]] || usage
    			since_ms=$(parse_since_ms "$2") || usage
    			since_set=1
    			shift 2
    			;;
    		-*) usage ;;
    		*)
    			[[ -z $folder ]] || usage
    			folder=$1
    			shift
    			;;
    	esac
    done
    [[ -n $folder && -f $folder/progress.md && ''${#worktree_list[@]} -gt 0 ]] || usage

    repo=$(frontmatter_value repo "$folder/progress.md")
    [[ -n $repo ]] || { printf 'run-metrics: no repo in progress.md\n' >&2; exit 1; }
    slug=$(basename "$folder")
    output_root="''${HOME}/p/llm-state/usage/$repo"
    mkdir -p "$output_root"
    output_file="$output_root/$slug.jsonl"
    today=$(LC_ALL=C gawk 'BEGIN { print strftime("%Y-%m-%d") }')

    claude_filter='
    	def text_of:
    		if type == "string" then .
    		elif type == "array" then ([.[] | select(.type == "text") | .text // ""] | join("\n"))
    		else "" end;
    	def sum_usage($name):
    		[.[] | select(.type == "assistant") | (.message.usage // {}) | .[$name] // 0] | add // 0;
    	[
    		([.[] | .cwd // empty] | .[0] // ""),
    		([.[] | select(.type == "assistant") | .message.model // empty] | .[-1] // "unknown"),
    		sum_usage("input_tokens"),
    		sum_usage("cache_creation_input_tokens"),
    		sum_usage("cache_read_input_tokens"),
    		sum_usage("output_tokens"),
    		([.[] | select(.type == "assistant")] | length),
    		([.[] | select(.type == "user") | .message.content? | select(type == "array") | .[] | select(.type == "tool_result" and (.is_error // false) == true)] | length),
    		([.[] | .timestamp // empty] | .[0] // ""),
    		([.[] | .timestamp // empty] | .[-1] // ""),
    		([.[] | select(.type == "user") | (.message.content | text_of)] | .[0] // "" | split("\n")[0] | split("\t") | join(" "))
    	] | @tsv'

    if [[ -d "''${HOME}/.claude/projects" ]]; then
    	while IFS= read -r file; do
    		line=$(jaq -s -r "$claude_filter" "$file" 2> /dev/null) || continue
    		IFS=$'\t' read -r cwd model input cache_write cache_read output_tokens turns denials first_ts last_ts prompt <<< "$line"
    		matched=0
    		for worktree in "''${worktree_list[@]}"; do
    			if is_under "$cwd" "$worktree"; then
    				matched=1
    				break
    			fi
    		done
    		[[ $matched -eq 1 ]] || continue
    		if [[ $since_set -eq 1 ]]; then
    			first_ms=$(iso_time_ms "$first_ts") || continue
    			[[ $first_ms -ge $since_ms ]] || continue
    		fi
    		phase=$(phase_of "$prompt")
    		wall_ms=$(wall_between "$first_ts" "$last_ts")
    		append_record "$phase" "$model" "$input" "$cache_write" "$cache_read" "$output_tokens" 0 "$wall_ms" "$turns" "$denials"
    	done < <(find "''${HOME}/.claude/projects" -type f -name '*.jsonl')
    fi

    opencode_filter='
    	(.info.location.directory // "") as $cwd |
    	(.info.model.id // "unknown") as $model |
    	(.info.tokens.input // 0) as $input |
    	(.info.tokens.cache.write // 0) as $cache_write |
    	(.info.tokens.cache.read // 0) as $cache_read |
    	(.info.tokens.output // 0) as $output |
    	(.info.cost // 0) as $cost |
    	(.info.time.updated // 0) - (.info.time.created // 0) as $wall |
    	([.messages[]? | select(.type == "assistant")] | length) as $turns |
    	([.messages[]? | select(.type == "assistant") | .content[]? | select(.type == "tool" and (.state.status // "") == "error")] | length) as $denials |
    	([.messages[]? | select(.type == "user") | (.text // "")] | .[0] // "" | split("\n")[0] | split("\t") | join(" ")) as $prompt |
    	(.info.time.created // "") as $created |
    	[$cwd, $model, $input, $cache_write, $cache_read, $output, $cost, (if $wall < 0 then 0 else $wall end), $turns, $denials, $prompt, $created] | @tsv'

    declare -A seen_session=()
    for worktree in "''${worktree_list[@]}"; do
    	list=$(cd "$worktree" && opencode session list --format json 2> /dev/null) || continue
    	while IFS=$'\t' read -r session_id directory; do
    		[[ -n $session_id ]] || continue
    		is_under "$directory" "$worktree" || continue
    		[[ -z ''${seen_session[$session_id]:-} ]] || continue
    		seen_session[$session_id]=1
    		export_data=$(cd "$worktree" && opencode session export "$session_id" 2> /dev/null) || continue
    		line=$(jaq -r "$opencode_filter" <<< "$export_data" 2> /dev/null) || continue
    		IFS=$'\t' read -r cwd model input cache_write cache_read output_tokens cost wall_ms turns denials prompt created <<< "$line"
    		if [[ $since_set -eq 1 ]]; then
    			[[ $created =~ ^[0-9]+$ ]] || continue
    			[[ $created -ge $since_ms ]] || continue
    		fi
    		phase=$(phase_of "$prompt")
    		append_record "$phase" "$model" "$input" "$cache_write" "$cache_read" "$output_tokens" "$cost" "$wall_ms" "$turns" "$denials"
    	done < <(jaq -r '.[]? | [.id, .directory] | @tsv' <<< "$list" 2> /dev/null)
    done

    if [[ ''${#record_list[@]} -gt 0 ]]; then
    	aggregated=$(printf '%s\n' "''${record_list[@]}" | jaq -s -c \
    		--arg plan "$repo/$slug" \
    		--arg date "$today" '
    		sort_by([.phase, .model])
    		| group_by([.phase, .model])
    		| map({
    			plan: $plan,
    			date: $date,
    			phase: .[0].phase,
    			model: .[0].model,
    			sessions: length,
    			input_tokens: (map(.input) | add // 0),
    			cache_write_tokens: (map(.cache_write) | add // 0),
    			cache_read_tokens: (map(.cache_read) | add // 0),
    			output_tokens: (map(.output) | add // 0),
    			cost_usd: (map(.cost) | add // 0),
    			wall_ms: (map(.wall_ms) | add // 0),
    			turns: (map(.turns) | add // 0),
    			denials: (map(.denials) | add // 0)
    		}) | .[]')
    	printf '%s\n' "$aggregated" > "$output_file"
    else
    	printf 'run-metrics: no sessions matched\n' >&2
    	: > "$output_file"
    fi
  '';
}
