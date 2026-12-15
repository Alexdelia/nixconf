{
  pkgs,
  agentCommit,
  opencode,
}:
let
  allowlist = import ./allowlist.nix;
  runMetrics = import ../run-metrics {
    inherit pkgs opencode;
  };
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
    ++ [
      agentCommit
      runMetrics
    ];
  excludeShellChecks = [ "SC2016" ];
  text = ''
    usage() {
    	printf 'usage: \033[1m%s \033[0m[\033[35m--model <model>\033[0m] [\033[35m--budget <usd>\033[0m] [\033[35m--agent-wait <minute>\033[0m] [\033[35m--allow <tool pattern>\033[0m]... \033[35m<llm-state branch folder> \033[0m[\033[35m<code worktree>\033[0m]\n' "$0"
    	exit 64
    }

    model=opus
    budget=20
    agent_wait=60
    allow_list=()
    budget_pattern='^[0-9]+(\.[0-9]+)?$'
    agent_wait_pattern='^[1-9][0-9]*$'
    while [[ ''${1:-} == --* ]]; do
    	case $1 in
    		--model)
    			[[ $# -ge 2 && -n $2 ]] || usage
    			model=$2
    			shift 2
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
    	jaq -c 'select(.type == "result")' "$1" 2> /dev/null | jaq -sc 'if length == 0 then empty else {result: (last.result // last.subtype), subtype: (last.subtype // ""), cost: (last.total_cost_usd // 0), duration_ms: (map(.duration_ms // 0) | add), turns: (map(.num_turns // 0) | add), denials: (map(.permission_denials // [] | length) | add)} end'
    }

    summarize() {
    	local metric=$1 folder=$2 next
    	if [[ -z $metric ]]; then
    		printf 'session: no result event\n'
    		return 0
    	fi
    	jaq -r '.result' <<< "$metric"
    	if [[ $(jaq -r '.subtype' <<< "$metric") == error_max_budget_usd ]]; then
    		next=$(frontmatter_value next "$folder/progress.md")
    		printf 'budget exhausted: spent %s usd, tasks left: %s; relaunch with a higher --budget\n' \
    			"$(jaq -r 'def usd: . * 100 | round / 100; .cost | usd' <<< "$metric")" "''${next:-none}"
    	fi
    	jaq -r 'def usd: . * 100 | round / 100; "session: cost \(.cost | usd) usd, \(.duration_ms) ms, \(.turns) turns, \(.denials) denials"' <<< "$metric"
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
    			if [[ $path != "$self" ]] && { [[ -f $path/AGENTS.md ]] || [[ -f $path/CLAUDE.md ]]; }; then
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
    if [[ -n $rule_holder ]] && [[ ! -f $worktree/AGENTS.md ]] && [[ ! -f $worktree/CLAUDE.md ]]; then
    	refuse "$rule_holder has a rule file, $worktree has none: link AGENTS.md (or CLAUDE.md) into the worktree"
    fi

    folder=$(realpath "$1")
    state_root=$(git -C "$folder" rev-parse --show-toplevel 2> /dev/null) || refuse "not in a git repo: $folder"

    repo=$(frontmatter_value repo "$folder/progress.md")
    branch=$(frontmatter_value branch "$folder/progress.md")
    [[ -n $repo && -n $branch ]] || refuse "progress.md has no repo or branch in $folder"

    log_dir=''${XDG_STATE_HOME:-$HOME/.local/state}/run-plan-headless
    mkdir -p "$log_dir"
    log="$log_dir/$repo-''${branch//\//-}-$(date +%Y-%m-%d-%H%M%S).jsonl"
    printf 'log: %s\n' "$log"

    claude_flag=(
    	--model "$model"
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

    session_status=0
    CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS=$((agent_wait * 60000)) claude -p "/run-plan $folder" "''${claude_flag[@]}" > "$log" || session_status=$?

    metric=$(session_metric_of "$log") || true
    summarize "$metric" "$folder"
    exit "$session_status"
  '';
}
