{ pkgs }:
pkgs.runCommand "run-plan-headless-check"
  {
    nativeBuildInputs = [
      pkgs.git
      (import ./. {
        inherit pkgs;
        agentCommit = import ../agent-commit { inherit pkgs; };
      })
    ];
  }
  ''
    export HOME="$TMPDIR"
    unset XDG_STATE_HOME
    git config --global user.name test
    git config --global user.email test@example.com

    git init -q -b main "$TMPDIR/state"
    git init -q -b main "$TMPDIR/worktree"
    folder="$TMPDIR/state/branch/demo"
    mkdir -p "$folder"
    state_root=$(realpath "$TMPDIR/state")
    log_dir="$HOME/.local/state/run-plan-headless"

    write_progress() {
    	printf -- '---\nrepo: demo\nbranch: feat\nstatus: %s\nwait: %s\n---\n%s\n' "$1" "$2" "$3" > "$folder/progress.md"
    }

    fake_dir="$TMPDIR/fake"
    mkdir -p "$fake_dir/bin"
    export FAKE_DIR="$fake_dir"
    export FAKE_PROGRESS="$folder/progress.md"
    cat > "$fake_dir/bin/claude" <<'FAKE'
    #!${pkgs.runtimeShell}
    printf ' %s' "$@" > "$FAKE_DIR/argv"
    pwd > "$FAKE_DIR/cwd"
    command -v agent-commit > "$FAKE_DIR/agent-commit-path" || true
    echo ran >> "$FAKE_DIR/ran"
    printf '%s\n' "$CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS" >> "$FAKE_DIR/ceiling"
    round=$(wc -l < "$FAKE_DIR/ran")
    if [[ -f $FAKE_DIR/round-$round ]]; then
    	cp "$FAKE_DIR/round-$round" "$FAKE_PROGRESS"
    fi
    echo '{"type":"system"}'
    if [[ $FAKE_RESULT == ok ]]; then
    	echo '{"type":"result","result":"done","total_cost_usd":1.5,"duration_ms":1000,"num_turns":3,"permission_denials":[{}]}'
    elif [[ $FAKE_RESULT == garbage ]]; then
    	echo '{"type":"result","result":"done","total_cost_usd":1.5,"duration_ms":1000,"num_turns":3,"permission_denials":[{}]}'
    	echo 'not json'
    elif [[ $FAKE_RESULT == resumed ]]; then
    	echo '{"type":"result","result":"waiting","total_cost_usd":1,"duration_ms":400,"num_turns":2,"permission_denials":[{}]}'
    	echo '{"type":"result","result":"done","total_cost_usd":3,"duration_ms":600,"num_turns":4,"permission_denials":[]}'
    elif [[ $FAKE_RESULT == error ]]; then
    	echo '{"type":"result","subtype":"error_max_budget_usd","total_cost_usd":2,"duration_ms":500,"num_turns":1,"permission_denials":[]}'
    fi
    exit "$FAKE_EXIT"
    FAKE
    chmod +x "$fake_dir/bin/claude"
    export PATH="$fake_dir/bin:$PATH"

    reset_fake() {
    	rm -rf "$fake_dir"/round-* "$fake_dir/ceiling" "$log_dir"
    	: > "$fake_dir/ran"
    	export FAKE_RESULT=ok FAKE_EXIT=0
    	write_progress build none initial
    }
    ran_count() { wc -l < "$fake_dir/ran"; }
    fake_round() { printf -- '---\nrepo: demo\nbranch: feat\nstatus: %s\nwait: %s\n---\n%s\n' "$2" "$3" "$4" > "$fake_dir/round-$1"; }
    fail() { echo "$1"; exit 1; }
    run_launcher() {
    	status=0
    	run-plan-headless "$@" > "$TMPDIR/stdout" 2> "$TMPDIR/stderr" || status=$?
    }
    expect_status() { [[ $status -eq $1 ]] || fail "bad status: $status, want $1: $2"; }
    expect_ran() { [[ $(ran_count) -eq $1 ]] || fail "bad ran count: $(ran_count), want $1: $2"; }
    expect_stdout() { grep -Fxq -- "$1" "$TMPDIR/stdout" || { cat "$TMPDIR/stdout"; fail "missing stdout line: $1"; }; }
    expect_stdout_part() { grep -Fq -- "$1" "$TMPDIR/stdout" || { cat "$TMPDIR/stdout"; fail "missing stdout part: $1"; }; }
    log_list() { find "$log_dir" -maxdepth 1 -name '*.jsonl' | sort; }

    reset_fake
    run_launcher --whole-plan "$folder" "$TMPDIR/worktree"
    expect_status 0 "plan mode"
    expect_ran 1 "plan mode"
    expect_ceiling() {
    	[[ $(wc -l < "$fake_dir/ceiling") -eq $1 && $(sort -u "$fake_dir/ceiling") == "$2" ]] || fail "bad background wait ceiling: $(tr '\n' ' ' < "$fake_dir/ceiling")"
    }
    expect_ceiling 1 3600000

    argv=$(< "$fake_dir/argv")
    expect_arg() {
    	[[ "$argv " == *" $1 "* ]] || { echo "missing arg: $1"; echo "argv: $argv"; exit 1; }
    }

    expect_arg "-p /run-plan $folder"
    expect_arg "--permission-mode acceptEdits"
    expect_arg "--add-dir $state_root"
    expect_arg "--disallowedTools ScheduleWakeup"
    expect_arg "--max-budget-usd 20"
    expect_arg "--output-format stream-json"
    expect_arg "--verbose"
    expect_arg "--allowedTools"
    for tool in Read Edit Write Glob Grep Agent Skill \
    	'Bash(git:*)' 'Bash(nix build:*)' 'Bash(nix flake check:*)' 'Bash(nix eval:*)' 'Bash(nix run:*)' \
    	'Bash(agent-commit:*)' 'Bash(llm-state-status:*)' 'Bash(fd:*)' 'Bash(rg:*)' 'Bash(ls:*)' \
    	'Bash(cat:*)' 'Bash(head:*)' 'Bash(tail:*)' 'Bash(wc:*)' 'Bash(diff:*)' 'Bash(mkdir:*)'; do
    	expect_arg "$tool"
    done

    [[ $(< "$fake_dir/cwd") == "$(realpath "$TMPDIR/worktree")" ]] || fail "bad cwd: $(< "$fake_dir/cwd")"
    [[ -s "$fake_dir/agent-commit-path" ]] || fail "agent-commit not on PATH"

    log=$(log_list)
    [[ $(wc -l <<< "$log") -eq 1 ]] || fail "bad log count: $log"
    [[ $log =~ /run-plan-headless/demo-feat-[0-9]{4}-[0-9]{2}-[0-9]{2}-[0-9]{6}\.jsonl$ ]] || fail "bad log name: $log"
    [[ $(wc -l < "$log") -eq 2 ]] || fail "bad log content"
    [[ ! -e $folder/task ]] || fail "log written under the llm-state folder"
    expect_stdout "log: $log"
    expect_stdout "done"
    expect_stdout "session plan: cost 1.5 usd, 1000 ms, 3 turns, 1 denials"
    expect_stdout "total: cost 1.5 usd, 1000 ms, 3 turns, 1 denials, 1 sessions"

    reset_fake
    export XDG_STATE_HOME="$TMPDIR/xdg"
    log_dir="$XDG_STATE_HOME/run-plan-headless"
    run_launcher --whole-plan "$folder" "$TMPDIR/worktree"
    expect_status 0 "xdg state home"
    [[ $(log_list | wc -l) -eq 1 ]] || fail "log not under XDG_STATE_HOME"
    unset XDG_STATE_HOME
    log_dir="$HOME/.local/state/run-plan-headless"

    reset_fake
    fake_round 1 build none "round 1"
    fake_round 2 build none "round 2"
    fake_round 3 land none "round 3"
    run_launcher "$folder" "$TMPDIR/worktree"
    expect_status 0 "per task until land"
    expect_ran 3 "per task until land"
    expect_ceiling 3 3600000
    argv=$(< "$fake_dir/argv")
    expect_arg "-p /run-plan $folder --one-task"
    expect_arg "--max-budget-usd 20"
    [[ $(log_list | wc -l) -eq 3 ]] || fail "bad per task log count"
    for round in 1 2 3; do
    	[[ $(log_list | grep -c -- "-$round\.jsonl$") -eq 1 ]] || fail "missing log of round $round"
    done
    expect_stdout "session 2: cost 1.5 usd, 1000 ms, 3 turns, 1 denials"
    expect_stdout "total: cost 4.5 usd, 3000 ms, 9 turns, 3 denials, 3 sessions"

    reset_fake
    run_launcher --whole-plan --budget 60 "$folder" "$TMPDIR/worktree"
    expect_status 0 "budget plan mode"
    argv=$(< "$fake_dir/argv")
    expect_arg "--max-budget-usd 60"

    reset_fake
    fake_round 1 land none "round 1"
    run_launcher --budget 1.5 "$folder" "$TMPDIR/worktree"
    expect_status 0 "budget before per task"
    argv=$(< "$fake_dir/argv")
    expect_arg "--max-budget-usd 1.5"
    expect_arg "-p /run-plan $folder --one-task"

    reset_fake
    fake_round 1 land none "round 1"
    run_launcher --budget 60 "$folder" "$TMPDIR/worktree"
    expect_status 0 "per task before budget"
    argv=$(< "$fake_dir/argv")
    expect_arg "--max-budget-usd 60"

    reset_fake
    for bad in abc 0 0.0 -5 1. .5 1e3 ""; do
    	run_launcher --budget "$bad" "$folder" "$TMPDIR/worktree"
    	expect_status 64 "bad budget: $bad"
    	expect_ran 0 "bad budget: $bad"
    done
    run_launcher --whole-plan "$folder" "$TMPDIR/worktree" --budget 60
    expect_status 64 "budget after folder"
    expect_ran 0 "budget after folder"
    run_launcher --whole-plan --budget
    expect_status 64 "budget without value"
    expect_ran 0 "budget without value"
    run_launcher --budget
    expect_status 64 "per task budget without value"
    expect_ran 0 "per task budget without value"
    run_launcher --whole-plan --budget 60
    expect_status 64 "budget without folder"
    expect_ran 0 "budget without folder"

    reset_fake
    run_launcher --whole-plan --agent-wait 90 "$folder" "$TMPDIR/worktree"
    expect_status 0 "agent wait plan mode"
    expect_ceiling 1 5400000

    reset_fake
    fake_round 1 build none "round 1"
    fake_round 2 land none "round 2"
    run_launcher --agent-wait 90 "$folder" "$TMPDIR/worktree"
    expect_status 0 "agent wait per task"
    expect_ceiling 2 5400000

    reset_fake
    for bad in abc 0 00 -5 1.5 1e3 07 ""; do
    	run_launcher --agent-wait "$bad" "$folder" "$TMPDIR/worktree"
    	expect_status 64 "bad agent wait: $bad"
    	expect_ran 0 "bad agent wait: $bad"
    done
    run_launcher --whole-plan --agent-wait
    expect_status 64 "agent wait without value"
    expect_ran 0 "agent wait without value"
    run_launcher --agent-wait
    expect_status 64 "per task agent wait without value"
    expect_ran 0 "per task agent wait without value"
    run_launcher --whole-plan "$folder" "$TMPDIR/worktree" --agent-wait 90
    expect_status 64 "agent wait after folder"
    expect_ran 0 "agent wait after folder"

    reset_fake
    run_launcher --whole-plan --allow 'Bash(cargo:*)' --allow 'Bash(just:*)' "$folder" "$TMPDIR/worktree"
    expect_status 0 "allow plan mode"
    argv=$(< "$fake_dir/argv")
    [[ "$argv " == *" Bash(mkdir:*) Bash(cargo:*) Bash(just:*) --max-budget-usd "* ]] || fail "allow not after built-in list: $argv"

    reset_fake
    fake_round 1 land none "round 1"
    run_launcher --allow 'Bash(cargo:*)' --budget 60 --allow 'Bash(just:*)' "$folder" "$TMPDIR/worktree"
    expect_status 0 "allow per task, any order"
    argv=$(< "$fake_dir/argv")
    expect_arg "Bash(cargo:*)"
    expect_arg "Bash(just:*)"
    expect_arg "--max-budget-usd 60"

    reset_fake
    run_launcher --whole-plan "$folder" "$TMPDIR/worktree"
    argv=$(< "$fake_dir/argv")
    [[ "$argv " == *" Bash(mkdir:*) --max-budget-usd 20 "* ]] || fail "built-in list changed without allow: $argv"

    reset_fake
    run_launcher --whole-plan --allow
    expect_status 64 "allow without value"
    expect_ran 0 "allow without value"
    run_launcher --whole-plan --allow "" "$folder" "$TMPDIR/worktree"
    expect_status 64 "allow empty value"
    expect_ran 0 "allow empty value"
    run_launcher --allow
    expect_status 64 "per task allow without value"
    expect_ran 0 "per task allow without value"
    run_launcher --whole-plan --bogus "$folder" "$TMPDIR/worktree"
    expect_status 64 "unknown flag"
    expect_ran 0 "unknown flag"

    reset_fake
    fake_round 1 build none "round 1"
    fake_round 2 build user "round 2 halts"
    fake_round 3 build none "never reached"
    run_launcher "$folder" "$TMPDIR/worktree"
    expect_status 0 "per task wait user"
    expect_ran 2 "per task wait user"

    reset_fake
    run_launcher "$folder" "$TMPDIR/worktree"
    expect_status 1 "per task no progress"
    expect_ran 1 "per task no progress"
    grep -Fq 'unchanged' "$TMPDIR/stderr" || fail "missing unchanged message"

    reset_fake
    export FAKE_EXIT=3
    run_launcher --whole-plan "$folder" "$TMPDIR/worktree"
    expect_status 3 "plan mode claude failure"
    expect_stdout "done"

    reset_fake
    export FAKE_EXIT=3
    fake_round 1 build none "round 1"
    run_launcher "$folder" "$TMPDIR/worktree"
    expect_status 3 "per task claude failure"
    expect_ran 1 "per task claude failure"

    reset_fake
    export FAKE_RESULT=none
    run_launcher --whole-plan "$folder" "$TMPDIR/worktree"
    expect_status 0 "no result event"
    expect_stdout "session plan: no result event"
    expect_stdout "total: cost 0.0 usd, 0 ms, 0 turns, 0 denials, 0 sessions"

    reset_fake
    export FAKE_RESULT=error
    run_launcher --whole-plan "$folder" "$TMPDIR/worktree"
    expect_status 0 "error result event"
    expect_stdout "error_max_budget_usd"
    expect_stdout "session plan: cost 2.0 usd, 500 ms, 1 turns, 0 denials"

    reset_fake
    export FAKE_RESULT=resumed
    run_launcher --whole-plan "$folder" "$TMPDIR/worktree"
    expect_status 0 "resumed session"
    expect_stdout "session plan: cost 3.0 usd, 1000 ms, 6 turns, 1 denials"
    expect_stdout "total: cost 3.0 usd, 1000 ms, 6 turns, 1 denials, 1 sessions"

    reset_fake
    git init -q -b main "$TMPDIR/main"
    git -C "$TMPDIR/main" commit -q --allow-empty -m init
    echo rule > "$TMPDIR/main/CLAUDE.md"
    git -C "$TMPDIR/main" worktree add -q -b feat "$TMPDIR/linked"
    run_launcher --whole-plan "$folder" "$TMPDIR/linked"
    expect_status 1 "worktree without CLAUDE.md"
    expect_ran 0 "worktree without CLAUDE.md"
    grep -Fq 'CLAUDE.md' "$TMPDIR/stderr" || fail "missing CLAUDE.md message"
    run_launcher --whole-plan "$folder" "$TMPDIR/main"
    expect_status 0 "main worktree with CLAUDE.md"
    ln -s "$TMPDIR/main/CLAUDE.md" "$TMPDIR/linked/CLAUDE.md"
    run_launcher --whole-plan "$folder" "$TMPDIR/linked"
    expect_status 0 "worktree with linked CLAUDE.md"

    reset_fake
    mkdir -p "$TMPDIR/state/branch/empty"
    run_launcher --whole-plan "$TMPDIR/state/branch/empty" "$TMPDIR/worktree"
    expect_status 1 "missing progress.md"
    expect_ran 0 "missing progress.md"

    run_launcher --whole-plan "$folder" "$TMPDIR/missing"
    expect_status 1 "missing worktree"
    expect_ran 0 "missing worktree"

    mkdir -p "$TMPDIR/plain"
    run_launcher --whole-plan "$folder" "$TMPDIR/plain"
    expect_status 1 "non git worktree"
    expect_ran 0 "non git worktree"

    mkdir -p "$TMPDIR/outside"
    cp "$folder/progress.md" "$TMPDIR/outside/progress.md"
    run_launcher --whole-plan "$TMPDIR/outside" "$TMPDIR/worktree"
    expect_status 1 "outside git repo"
    expect_ran 0 "outside git repo"

    run_launcher --whole-plan
    expect_status 64 "no argument"
    expect_ran 0 "no argument"

    run_launcher
    expect_status 64 "per task without folder"
    expect_ran 0 "per task without folder"

    reset_fake
    export FAKE_RESULT=garbage
    run_launcher --whole-plan "$folder" "$TMPDIR/worktree"
    expect_status 0 "non json log line"
    expect_stdout "total: cost 1.5 usd, 1000 ms, 3 turns, 1 denials, 1 sessions"
    [[ ! -s "$TMPDIR/stderr" ]] || fail "unexpected stderr: $(< "$TMPDIR/stderr")"

    reset_fake
    printf -- '---\nrepo: demo\nbranch: fix/thing\nstatus: build\nwait: none\n---\n' > "$folder/progress.md"
    run_launcher --whole-plan "$folder" "$TMPDIR/worktree"
    expect_status 0 "slash in branch"
    [[ $(log_list) =~ /demo-fix-thing-[0-9]{4}-[0-9]{2}-[0-9]{2}-[0-9]{6}\.jsonl$ ]] || fail "bad log name: $(log_list)"

    reset_fake
    fake_round 1 build "user " "round 1 halts, trailing space"
    fake_round 2 build none "never reached"
    run_launcher "$folder" "$TMPDIR/worktree"
    expect_status 0 "wait value with trailing space"
    expect_ran 1 "wait value with trailing space"

    reset_fake
    printf -- '---\nstatus: build\n---\n' > "$folder/progress.md"
    run_launcher --whole-plan "$folder" "$TMPDIR/worktree"
    expect_status 1 "no repo or branch"
    expect_ran 0 "no repo or branch"
    grep -Fq 'repo or branch' "$TMPDIR/stderr" || fail "missing repo or branch message"

    reset_fake
    git init -q -b main "$TMPDIR/seed"
    git -C "$TMPDIR/seed" commit -q --allow-empty -m init
    mkdir "$TMPDIR/bare"
    git clone -q --bare "$TMPDIR/seed" "$TMPDIR/bare/.bare"
    git -C "$TMPDIR/bare/.bare" worktree add -q "$TMPDIR/bare/main" main
    git -C "$TMPDIR/bare/.bare" worktree add -q -b feat "$TMPDIR/bare/feat"
    echo rule > "$TMPDIR/bare/CLAUDE.md"
    run_launcher --whole-plan "$folder" "$TMPDIR/bare/feat"
    expect_status 0 "bare layout, CLAUDE.md above the worktrees"
    echo rule > "$TMPDIR/bare/main/CLAUDE.md"
    run_launcher --whole-plan "$folder" "$TMPDIR/bare/feat"
    expect_status 1 "bare layout, main worktree has CLAUDE.md"

    touch $out
  ''
