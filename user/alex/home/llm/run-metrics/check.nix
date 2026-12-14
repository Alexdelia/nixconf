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
    mkdir -p "$HOME/.claude/projects/demo" "$worktree" "$FAKE_OPENCODE_DIR" \
    	"$TMPDIR/state/repo/demo/branch/sample" "$TMPDIR/state/repo/demo/branch/empty"
    printf -- '---\nrepo: demo\nbranch: feat\n---\n' > "$TMPDIR/state/repo/demo/branch/sample/progress.md"
    printf -- '---\nrepo: demo\nbranch: feat\n---\n' > "$TMPDIR/state/repo/demo/branch/empty/progress.md"

    for name in main review retro other; do
    	sed "s|/WORKTREE|$worktree|g" "${./fixture/claude}/$name.jsonl" > "$HOME/.claude/projects/demo/$name.jsonl"
    done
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

    mkdir "$TMPDIR/no-sessions"
    run-metrics "$TMPDIR/state/repo/demo/branch/empty" --worktree "$TMPDIR/no-sessions"
    empty_output="$HOME/p/llm-state/usage/demo/empty.jsonl"
    [[ -f $empty_output ]] || fail "missing empty usage file"
    [[ ! -s $empty_output ]] || fail "empty usage file not empty"

    run-metrics "$TMPDIR/state/repo/demo/branch/empty" --worktree "$TMPDIR/no-sessions"
    [[ ! -s $empty_output ]] || fail "no-session usage file not empty"

    touch $out
  ''
