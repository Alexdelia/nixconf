{
  pkgs,
  agentCommit,
}:
let
  allowlist = import ./allowlist.nix;
in
pkgs.writeShellApplication {
  name = "run-plan-headless";
  runtimeInputs =
    with pkgs;
    [
      git
      jaq
      uutils-coreutils-noprefix
    ]
    ++ [ agentCommit ];
  excludeShellChecks = [ "SC2016" ];
  text = ''
    usage() {
    	printf 'usage: \033[1m%s \033[0m[\033[35m--whole-plan\033[0m] [\033[35m--budget <usd>\033[0m] [\033[35m--agent-wait <minute>\033[0m] [\033[35m--allow <tool pattern>\033[0m]... \033[35m<llm-state branch folder> \033[0m[\033[35m<code worktree>\033[0m]\n' "$0"
    	exit 64
    }

    per_task=1
    budget=20
    agent_wait=60
    allow_list=()
    budget_pattern='^[0-9]+(\.[0-9]+)?$'
    agent_wait_pattern='^[1-9][0-9]*$'
    while [[ ''${1:-} == --* ]]; do
    	case $1 in
    		--whole-plan)
    			per_task=0
    			shift
    			;;
    		--budget)
    			[[ $# -ge 2 && $2 =~ $budget_pattern && $2 =~ [1-9] ]] || usage
    			budget=$2
    			shift 2
    			;;
    		--agent-wait)
    			[[ $# -ge 2 && $2 =~ $agent_wait_pattern ]] || usage
    			agent_wait=$2
    			shift 2
    			;;
    		--allow)
    			[[ $# -ge 2 && -n $2 ]] || usage
    			allow_list+=("$2")
    			shift 2
    			;;
    		*) usage ;;
    	esac
    done

    if [[ $# -lt 1 || $# -gt 2 ]]; then
    	usage
    fi

    refuse() {
    	printf 'run-plan-headless: %s\n' "$1" >&2
    	exit 1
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

    session_metric_of() {
    	jaq -c 'select(.type == "result")' "$1" 2> /dev/null | jaq -sc 'if length == 0 then empty else {result: (last.result // last.subtype), cost: (last.total_cost_usd // 0), duration_ms: (map(.duration_ms // 0) | add), turns: (map(.num_turns // 0) | add), denials: (map(.permission_denials // [] | length) | add)} end'
    }

    summarize() {
    	local label=$1 metric=$2
    	if [[ -z $metric ]]; then
    		printf 'session %s: no result event\n' "$label"
    		return 0
    	fi
    	jaq -r '.result' <<< "$metric"
    	jaq -r --arg label "$label" 'def usd: . * 100 | round / 100; "session \($label): cost \(.cost | usd) usd, \(.duration_ms) ms, \(.turns) turns, \(.denials) denials"' <<< "$metric"
    }

    summarize_total() {
    	printf '%s\n' "$@" | jaq -rs 'def usd: . * 100 | round / 100; def sum(f): map(f) | add // 0; "total: cost \(sum(.cost) | usd) usd, \(sum(.duration_ms)) ms, \(sum(.turns)) turns, \(sum(.denials)) denials, \(length) sessions"' || true
    }

    run_session() {
    	local label=$1 prompt=$2 log="$log_stem$3.jsonl" metric
    	printf 'log: %s\n' "$log"
    	session_status=0
    	CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS=$((agent_wait * 60000)) claude -p "$prompt" "''${claude_flag[@]}" > "$log" || session_status=$?
    	metric=$(session_metric_of "$log") || true
    	if [[ -n $metric ]]; then
    		metric_list+=("$metric")
    	fi
    	summarize "$label" "$metric"
    }

    progress_halted() {
    	[[ $(frontmatter_value wait "$folder/progress.md") == user || $(frontmatter_value status "$folder/progress.md") == land ]]
    }

    run_per_task() {
    	local round=1 progress_before
    	while true; do
    		progress_before=$(< "$folder/progress.md")
    		run_session "$round" "/run-plan $folder --one-task" "-$round"
    		if [[ $session_status -ne 0 ]] || progress_halted; then
    			return 0
    		fi
    		if [[ $(< "$folder/progress.md") == "$progress_before" ]]; then
    			printf 'run-plan-headless: round %s left progress.md unchanged\n' "$round" >&2
    			session_status=1
    			return 0
    		fi
    		round=$((round + 1))
    	done
    }

    rule_holder_of() {
    	local self line path='''
    	self=$(realpath "$1")
    	while IFS= read -r line; do
    		if [[ $line == "worktree "* ]]; then
    			path=''${line#worktree }
    		elif [[ $line == bare ]]; then
    			path='''
    		elif [[ -z $line && -n $path ]]; then
    			if [[ $path != "$self" && -f $path/CLAUDE.md ]]; then
    				printf '%s\n' "$path"
    				return 0
    			fi
    			path='''
    		fi
    	done < <(git -C "$1" worktree list --porcelain; echo)
    	return 0
    }

    [[ -f $1/progress.md ]] || refuse "no progress.md in $1"

    worktree=''${2:-$PWD}
    [[ -d $worktree ]] || refuse "no worktree at $worktree"
    git -C "$worktree" rev-parse --is-inside-work-tree > /dev/null 2>&1 || refuse "not a git work tree: $worktree"

    rule_holder=$(rule_holder_of "$worktree")
    if [[ -n $rule_holder && ! -f $worktree/CLAUDE.md ]]; then
    	refuse "$rule_holder has a CLAUDE.md, $worktree has none: link it into the worktree"
    fi

    folder=$(realpath "$1")
    state_root=$(git -C "$folder" rev-parse --show-toplevel 2> /dev/null) || refuse "not in a git repo: $folder"

    repo=$(frontmatter_value repo "$folder/progress.md")
    branch=$(frontmatter_value branch "$folder/progress.md")
    [[ -n $repo && -n $branch ]] || refuse "progress.md has no repo or branch in $folder"

    log_dir=''${XDG_STATE_HOME:-$HOME/.local/state}/run-plan-headless
    mkdir -p "$log_dir"
    log_stem="$log_dir/$repo-''${branch//\//-}-$(date +%Y-%m-%d-%H%M%S)"

    claude_flag=(
    	--permission-mode acceptEdits
    	--add-dir "$state_root"
    	--disallowedTools ScheduleWakeup
    	--allowedTools
    	${pkgs.lib.concatMapStringsSep "\n\t" pkgs.lib.escapeShellArg allowlist}
    	"''${allow_list[@]}"
    	--max-budget-usd "$budget"
    	--output-format stream-json
    	--verbose
    )

    cd "$worktree"

    metric_list=()
    session_status=0
    if [[ $per_task -eq 1 ]]; then
    	run_per_task
    else
    	run_session plan "/run-plan $folder" ""
    fi

    summarize_total "''${metric_list[@]}"
    exit "$session_status"
  '';
}
