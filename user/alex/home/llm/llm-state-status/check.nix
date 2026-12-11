{ pkgs }:
pkgs.runCommand "llm-state-status-check"
  {
    nativeBuildInputs = [
      pkgs.diffutils
      (import ./. { inherit pkgs; })
    ];
  }
  ''
    llm-state-status ${./fixture} > "$TMPDIR/actual.txt"
    diff ${./expected.txt} "$TMPDIR/actual.txt"

    mkdir "$TMPDIR/empty_root"
    status=0
    llm-state-status "$TMPDIR/empty_root" > "$TMPDIR/empty.txt" || status=$?
    [[ $status -eq 0 ]] || { echo "empty_root exit: $status"; exit 1; }
    [[ ! -s "$TMPDIR/empty.txt" ]] || { echo "empty_root printed"; cat "$TMPDIR/empty.txt"; exit 1; }

    status=0
    llm-state-status "$TMPDIR/absent_root" > "$TMPDIR/absent.txt" 2> "$TMPDIR/absent.err" || status=$?
    [[ $status -ne 0 ]] || { echo "absent_root exit 0"; exit 1; }
    [[ ! -s "$TMPDIR/absent.txt" ]] || { echo "absent_root printed"; exit 1; }
    [[ -s "$TMPDIR/absent.err" ]] || { echo "absent_root silent"; exit 1; }

    touch $out
  ''
