{
  pkgs,
  agentCommit,
  budgetUsd ? 20,
}:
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
  text = ''
    if [[ $# -lt 1 || $# -gt 2 ]]; then
    	printf 'usage: \033[1m%s \033[35m<llm-state branch folder> \033[0m[\033[35m<code worktree>\033[0m]\n' "$0"
    	exit 64
    fi

    refuse() {
    	printf 'run-plan-headless: %s\n' "$1" >&2
    	exit 1
    }

    summarize() {
    	local result
    	result=$(jaq -c 'select(.type == "result")' "$1" | tail -n 1)
    	[[ -n $result ]] || return 0
    	jaq -r '.result' <<< "$result"
    	jaq -r '"permission denials: \(.permission_denials | length)"' <<< "$result"
    }

    [[ -f $1/progress.md ]] || refuse "no progress.md in $1"

    worktree=''${2:-$PWD}
    [[ -d $worktree ]] || refuse "no worktree at $worktree"
    git -C "$worktree" rev-parse --is-inside-work-tree > /dev/null 2>&1 || refuse "not a git work tree: $worktree"

    folder=$(realpath "$1")
    state_root=$(git -C "$folder" rev-parse --show-toplevel 2> /dev/null) || refuse "not in a git repo: $folder"

    mkdir -p "$folder/task"
    log="$folder/task/headless-$(date +%Y-%m-%d-%H%M%S).jsonl"

    claude_flag=(
    	-p "/run-plan $folder"
    	--permission-mode acceptEdits
    	--add-dir "$state_root"
    	--disallowedTools ScheduleWakeup
    	--allowedTools
    	Read
    	Edit
    	Write
    	Glob
    	Grep
    	Agent
    	Skill
    	'Bash(git:*)'
    	'Bash(nix build:*)'
    	'Bash(nix flake check:*)'
    	'Bash(nix eval:*)'
    	'Bash(nix run:*)'
    	'Bash(agent-commit:*)'
    	'Bash(llm-state-status:*)'
    	'Bash(fd:*)'
    	'Bash(rg:*)'
    	'Bash(ls:*)'
    	'Bash(cat:*)'
    	'Bash(head:*)'
    	'Bash(tail:*)'
    	'Bash(wc:*)'
    	'Bash(diff:*)'
    	'Bash(mkdir:*)'
    	--max-budget-usd ${toString budgetUsd}
    	--output-format stream-json
    	--verbose
    )

    cd "$worktree"

    status=0
    claude "''${claude_flag[@]}" > "$log" || status=$?

    summarize "$log" || true
    exit "$status"
  '';
}
