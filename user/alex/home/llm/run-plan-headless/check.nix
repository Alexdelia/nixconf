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
    git config --global user.name test
    git config --global user.email test@example.com

    git init -q -b main "$TMPDIR/state"
    git init -q -b main "$TMPDIR/worktree"
    folder="$TMPDIR/state/branch/demo"
    mkdir -p "$folder"
    touch "$folder/progress.md"
    state_root=$(realpath "$TMPDIR/state")

    fake_dir="$TMPDIR/fake"
    mkdir -p "$fake_dir/bin"
    export FAKE_DIR="$fake_dir"
    cat > "$fake_dir/bin/claude" <<'FAKE'
    #!${pkgs.runtimeShell}
    printf ' %s' "$@" > "$FAKE_DIR/argv"
    pwd > "$FAKE_DIR/cwd"
    command -v agent-commit > "$FAKE_DIR/agent-commit-path" || true
    echo ran >> "$FAKE_DIR/ran"
    echo '{"type":"system"}'
    echo '{"type":"result","result":"done","permission_denials":[{}]}'
    exit 0
    FAKE
    chmod +x "$fake_dir/bin/claude"
    export PATH="$fake_dir/bin:$PATH"

    status=0
    run-plan-headless "$folder" "$TMPDIR/worktree" > "$TMPDIR/stdout" || status=$?
    [[ $status -eq 0 ]] || { echo "bad status: $status"; exit 1; }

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

    [[ $(< "$fake_dir/cwd") == "$(realpath "$TMPDIR/worktree")" ]] || { echo "bad cwd: $(< "$fake_dir/cwd")"; exit 1; }
    [[ -s "$fake_dir/agent-commit-path" ]] || { echo "agent-commit not on PATH"; exit 1; }

    log_count=$(find "$folder/task" -maxdepth 1 -name 'headless-*.jsonl' | wc -l)
    [[ $log_count -eq 1 ]] || { echo "bad log count: $log_count"; exit 1; }
    log=$(find "$folder/task" -maxdepth 1 -name 'headless-*.jsonl')
    [[ $(wc -l < "$log") -eq 2 ]] || { echo "bad log content"; exit 1; }
    [[ $log =~ headless-[0-9]{4}-[0-9]{2}-[0-9]{2}-[0-9]{6}\.jsonl$ ]] || { echo "bad log name: $log"; exit 1; }

    grep -Fxq 'done' "$TMPDIR/stdout" || { echo "missing result text"; exit 1; }
    grep -Fxq 'permission denials: 1' "$TMPDIR/stdout" || { echo "missing denial count"; exit 1; }

    ran_count() { wc -l < "$fake_dir/ran"; }

    mkdir -p "$TMPDIR/state/branch/empty"
    before=$(ran_count)
    status=0
    run-plan-headless "$TMPDIR/state/branch/empty" "$TMPDIR/worktree" > /dev/null 2>&1 || status=$?
    [[ $status -eq 1 ]] || { echo "missing progress.md status: $status"; exit 1; }
    [[ $(ran_count) -eq $before ]] || { echo "claude ran without progress.md"; exit 1; }

    status=0
    run-plan-headless "$folder" "$TMPDIR/missing" > /dev/null 2>&1 || status=$?
    [[ $status -eq 1 ]] || { echo "missing worktree status: $status"; exit 1; }
    [[ $(ran_count) -eq $before ]] || { echo "claude ran without worktree"; exit 1; }

    mkdir -p "$TMPDIR/plain"
    status=0
    run-plan-headless "$folder" "$TMPDIR/plain" > /dev/null 2>&1 || status=$?
    [[ $status -eq 1 ]] || { echo "non git worktree status: $status"; exit 1; }
    [[ $(ran_count) -eq $before ]] || { echo "claude ran in non git dir"; exit 1; }

    mkdir -p "$TMPDIR/outside"
    touch "$TMPDIR/outside/progress.md"
    status=0
    run-plan-headless "$TMPDIR/outside" "$TMPDIR/worktree" > /dev/null 2>&1 || status=$?
    [[ $status -eq 1 ]] || { echo "outside git repo status: $status"; exit 1; }
    [[ $(ran_count) -eq $before ]] || { echo "claude ran outside git repo"; exit 1; }

    status=0
    run-plan-headless > /dev/null 2>&1 || status=$?
    [[ $status -eq 64 ]] || { echo "bad usage status: $status"; exit 1; }
    [[ $(ran_count) -eq $before ]] || { echo "claude ran on usage error"; exit 1; }

    touch $out
  ''
