{ pkgs }:
let
  fakeOpencode = pkgs.writeShellApplication {
    name = "opencode";
    runtimeInputs = [ pkgs.uutils-coreutils-noprefix ];
    text = ''
      if [[ ''${1:-} == session && ''${2:-} == list ]]; then
      	cat "$FAKE_OPENCODE_DIR/list.json"
      elif [[ ''${1:-} == session && ''${2:-} == export ]]; then
      	cat "$FAKE_OPENCODE_DIR/''${3:-}.json"
      else
      	exit 1
      fi
    '';
  };

  runMetrics = import ./. {
    inherit pkgs;
    opencode = fakeOpencode;
  };
in
pkgs.runCommand "run-metrics-check"
  {
    nativeBuildInputs = [
      pkgs.diffutils
      pkgs.gnused
      pkgs.jaq
      runMetrics
    ];
  }
  ''
    export HOME="$TMPDIR/home"
    export FAKE_OPENCODE_DIR="$TMPDIR/opencode"
    worktree="$TMPDIR/worktree"
    default_worktree="$TMPDIR/default-worktree"
    mkdir -p "$HOME/.claude/projects/demo" "$worktree" "$default_worktree" "$FAKE_OPENCODE_DIR" \
    	"$TMPDIR/state/repo/demo/branch/sample" "$TMPDIR/state/repo/demo/branch/empty" "$TMPDIR/state/repo/demo/branch/default"
    printf -- '---\nrepo: demo\nbranch: feat\n---\n' > "$TMPDIR/state/repo/demo/branch/sample/progress.md"
    printf -- '---\nrepo: demo\nbranch: feat\n---\n' > "$TMPDIR/state/repo/demo/branch/empty/progress.md"
    printf -- '---\nrepo: demo\nbranch: feat\n---\n' > "$TMPDIR/state/repo/demo/branch/default/progress.md"

    for name in main review retro other; do
    	sed "s|/WORKTREE|$worktree|g" "${./fixture/claude}/$name.jsonl" > "$HOME/.claude/projects/demo/$name.jsonl"
    done
    sed "s|/DEFAULT_WORKTREE|$default_worktree|g" "${./fixture/claude}/default.jsonl" > "$HOME/.claude/projects/demo/default.jsonl"
    for name in list ses_build_1 ses_build_2 ses_other; do
    	sed "s|/WORKTREE|$worktree|g" "${./fixture/opencode}/$name.json" > "$FAKE_OPENCODE_DIR/$name.json"
    done

    fail() { echo "$1"; exit 1; }

    run-metrics "$TMPDIR/state/repo/demo/branch/sample" --worktree "$worktree"
    output="$HOME/p/llm-state/usage/demo/sample.jsonl"
    [[ -f $output ]] || fail "missing usage file"
    jaq -S -c -s 'map(.date = "DATE") | sort_by(.phase, .model)' "$output" > "$TMPDIR/actual.json"
    jaq -S -c 'map(.date = "DATE") | sort_by(.phase, .model)' ${./fixture/expected.json} > "$TMPDIR/expected.json"
    diff "$TMPDIR/expected.json" "$TMPDIR/actual.json"

    run-metrics "$TMPDIR/state/repo/demo/branch/sample" --worktree "$worktree"
    jaq -S -c -s 'map(.date = "DATE") | sort_by(.phase, .model)' "$output" > "$TMPDIR/actual-again.json"
    diff "$TMPDIR/actual.json" "$TMPDIR/actual-again.json"

    run-metrics "$TMPDIR/state/repo/demo/branch/default" --worktree "$default_worktree"
    default_output="$HOME/p/llm-state/usage/demo/default.jsonl"
    [[ -f $default_output ]] || fail "missing default usage file"
    jaq -e -s '
    	length == 1 and
    	(.[0].phase == "build") and
    	(.[0].model == "claude-opus-5-5") and
    	(.[0].sessions == 1) and
    	(.[0].input_tokens == 7) and
    	(.[0].cache_write_tokens == 8) and
    	(.[0].cache_read_tokens == 9) and
    	(.[0].output_tokens == 10) and
    	(.[0].wall_ms == 2000) and
    	(.[0].turns == 1) and
    	(.[0].denials == 0)
    ' "$default_output" > /dev/null || fail "default worktree row mismatch"

    run-metrics "$TMPDIR/state/repo/demo/branch/sample" --worktree "$worktree" --worktree "$default_worktree" --since 2026-12-14T10:00:30Z
    jaq -S -c -s 'map(.date = "DATE") | sort_by(.phase, .model)' "$output" > "$TMPDIR/since-iso.json"
    jaq -e -s '
    	(map(.date = "DATE") | sort_by(.phase, .model)) as $rows |
    	($rows | map(.phase) | sort) as $phases |
    	($rows | map(select(.phase == "build")) | .[0]) as $build |
    	($rows | map(select(.phase == "retro")) | .[0]) as $retro |
    	($rows | map(select(.phase == "review-wave-1")) | .[0]) as $review |
    	($rows | length) == 3 and
    	($phases == ["build", "retro", "review-wave-1"]) and
    	($rows | map(select(.phase == "build" and .model == "claude-opus-5-5")) | length) == 0 and
    	($build.model == "deepseek-v4.1-flash") and
    	($build.sessions == 1) and
    	($build.wall_ms == 3000) and
    	($build.turns == 1) and
    	($build.input_tokens == 1) and
    	($build.cache_write_tokens == 0) and
    	($build.cache_read_tokens == 3) and
    	($build.output_tokens == 2) and
    	($build.cost_usd == 0) and
    	($build.denials == 0) and
    	($retro.model == "claude-opus-5-5") and
    	($retro.sessions == 1) and
    	($retro.wall_ms == 3000) and
    	($retro.turns == 1) and
    	($retro.input_tokens == 2) and
    	($retro.cache_write_tokens == 3) and
    	($retro.cache_read_tokens == 4) and
    	($retro.output_tokens == 5) and
    	($review.model == "claude-opus-5-5") and
    	($review.sessions == 1) and
    	($review.wall_ms == 10000) and
    	($review.turns == 2) and
    	($review.input_tokens == 6) and
    	($review.cache_write_tokens == 7) and
    	($review.cache_read_tokens == 8) and
    	($review.output_tokens == 9) and
    	($review.denials == 1)
    ' "$output" > /dev/null || fail "since filter output mismatch"

    run-metrics "$TMPDIR/state/repo/demo/branch/sample" --worktree "$worktree" --worktree "$default_worktree" --since 1797242430000
    jaq -S -c -s 'map(.date = "DATE") | sort_by(.phase, .model)' "$output" > "$TMPDIR/since-epoch.json"
    diff "$TMPDIR/since-iso.json" "$TMPDIR/since-epoch.json"

    status=0
    run-metrics "$TMPDIR/state/repo/demo/branch/sample" --worktree "$worktree" --since not-a-time 2> "$TMPDIR/invalid-since.stderr" || status=$?
    [[ $status -eq 64 ]] || fail "invalid --since exit status $status"
    read -r usage_line < "$TMPDIR/invalid-since.stderr"
    [[ $usage_line == usage:* ]] || fail "invalid --since missing usage"

    status=0
    run-metrics "$TMPDIR/state/repo/demo/branch/sample" --worktree "$worktree" --since 2> "$TMPDIR/missing-since.stderr" || status=$?
    [[ $status -eq 64 ]] || fail "missing --since argument exit status $status"
    read -r usage_line < "$TMPDIR/missing-since.stderr"
    [[ $usage_line == usage:* ]] || fail "missing --since argument missing usage"

    run-metrics "$TMPDIR/state/repo/demo/branch/sample" --worktree "$worktree" --worktree "$default_worktree" --since 2030-01-01T00:00:00Z 2> "$TMPDIR/since-empty.stderr"
    [[ $(< "$TMPDIR/since-empty.stderr") == "run-metrics: no sessions matched" ]] || fail "missing since-empty warning"
    [[ -f $output ]] || fail "missing since-empty usage file"
    [[ ! -s $output ]] || fail "since-empty usage file not empty"

    mkdir "$TMPDIR/no-sessions"
    if ! run-metrics "$TMPDIR/state/repo/demo/branch/empty" --worktree "$TMPDIR/no-sessions" 2> "$TMPDIR/no-sessions.stderr"; then
    	fail "no-session run failed"
    fi
    [[ $(< "$TMPDIR/no-sessions.stderr") == "run-metrics: no sessions matched" ]] || fail "missing no-session warning"
    empty_output="$HOME/p/llm-state/usage/demo/empty.jsonl"
    [[ -f $empty_output ]] || fail "missing empty usage file"
    [[ ! -s $empty_output ]] || fail "empty usage file not empty"

    if ! run-metrics "$TMPDIR/state/repo/demo/branch/empty" --worktree "$TMPDIR/no-sessions" 2> "$TMPDIR/no-sessions.stderr"; then
    	fail "second no-session run failed"
    fi
    [[ $(< "$TMPDIR/no-sessions.stderr") == "run-metrics: no sessions matched" ]] || fail "missing second no-session warning"
    [[ ! -s $empty_output ]] || fail "no-session usage file not empty"

    touch $out
  ''
