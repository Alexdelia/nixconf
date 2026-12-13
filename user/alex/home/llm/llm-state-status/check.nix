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

    mkdir "$TMPDIR/proposal_only_root" "$TMPDIR/proposal_only_root/proposal"
    echo one > "$TMPDIR/proposal_only_root/proposal/one.md"
    echo two > "$TMPDIR/proposal_only_root/proposal/two.md"
    status=0
    llm-state-status "$TMPDIR/proposal_only_root" > "$TMPDIR/proposal_only.txt" || status=$?
    [[ $status -eq 0 ]] || { echo "proposal_only_root exit: $status"; exit 1; }
    printf 'proposal: 2 open\n' > "$TMPDIR/proposal_only.expected"
    diff "$TMPDIR/proposal_only.expected" "$TMPDIR/proposal_only.txt"

    status=0
    llm-state-status "$TMPDIR/absent_root" > "$TMPDIR/absent.txt" 2> "$TMPDIR/absent.err" || status=$?
    [[ $status -ne 0 ]] || { echo "absent_root exit 0"; exit 1; }
    [[ ! -s "$TMPDIR/absent.txt" ]] || { echo "absent_root printed"; exit 1; }
    [[ -s "$TMPDIR/absent.err" ]] || { echo "absent_root silent"; exit 1; }

    touch $out
  ''
