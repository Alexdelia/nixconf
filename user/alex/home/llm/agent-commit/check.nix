{ pkgs }:
let
  model = import ../opencode-model.nix;
in
pkgs.runCommand "agent-commit-check"
  {
    nativeBuildInputs = [
      pkgs.git
      (import ./. { inherit pkgs; })
    ];
  }
  ''
    unset CLAUDECODE OPENCODE AGENT_MODEL

    export HOME="$TMPDIR"
    git config --global user.name test
    git config --global user.email test@example.com
    git init -q -b main "$TMPDIR/repo"
    cd "$TMPDIR/repo"
    echo base > file
    git add file
    git commit -q -m base

    commit_count() { git rev-list --count HEAD; }

    stage_change() {
    	echo "$RANDOM" >> file
    	git add file
    }

    expect_commit() {
    	local before
    	before=$(commit_count)
    	stage_change
    	agent-commit "$2" "$1"
    	[[ $(commit_count) -eq $((before + 1)) ]] || { echo "not committed: $1"; exit 1; }
    }

    expect_refuse() {
    	local before
    	before=$(commit_count)
    	stage_change
    	if agent-commit "$2" "$1"; then
    		echo "accepted: $1"
    		exit 1
    	fi
    	[[ $(commit_count) -eq $before ]] || { echo "committed: $1"; exit 1; }
    	git reset -q
    }

    expect_commit 'feat(app): add `x.y` probe' "Opus 5.5"
    expected=$'feat(app): add `x.y` probe\n\nCo-Authored-By: Opus 5.5'
    [[ $(git log -1 --format=%B) == "$expected" ]] || { echo "bad message"; exit 1; }

    stage_change
    OPENCODE=1 agent-commit 'feat: opencode model'
    expected=$'feat: opencode model\n\nCo-Authored-By: ${model.name}'
    [[ $(git log -1 --format=%B) == "$expected" ]] || { echo "bad opencode model"; exit 1; }

    stage_change
    CLAUDECODE=1 agent-commit 'feat: claude code model'
    expected=$'feat: claude code model\n\nCo-Authored-By: Opus 5.5'
    [[ $(git log -1 --format=%B) == "$expected" ]] || { echo "bad claude code model"; exit 1; }

    stage_change
    CLAUDECODE=1 OPENCODE=1 agent-commit 'feat: both markers'
    expected=$'feat: both markers\n\nCo-Authored-By: Opus 5.5'
    [[ $(git log -1 --format=%B) == "$expected" ]] || { echo "bad both markers model"; exit 1; }

    stage_change
    AGENT_MODEL='Claude Code' OPENCODE=1 agent-commit 'feat: model from env'
    expected=$'feat: model from env\n\nCo-Authored-By: Claude Code'
    [[ $(git log -1 --format=%B) == "$expected" ]] || { echo "bad env model"; exit 1; }

    stage_change
    before=$(commit_count)
    if agent-commit 'feat: no harness marker'; then
    	echo "accepted no harness marker"
    	exit 1
    fi
    [[ $(commit_count) -eq $before ]] || { echo "committed no harness marker"; exit 1; }
    git reset -q

    expect_commit 'fix: `a::b` path' "Opus 5.5"
    expect_commit 'dep: nix flake update' "Opus 5.5"

    body=$(printf 'x%.0s' $(seq 1 74))
    expect_commit "feat: $body" "Opus 5.5"
    expect_refuse "feat: ''${body}y" "Opus 5.5"

    expect_refuse 'Feat: x' "Opus 5.5"
    expect_refuse 'feat: Add x' "Opus 5.5"
    expect_refuse 'feat: add x.' "Opus 5.5"
    expect_refuse 'add x' "Opus 5.5"
    expect_refuse 'wip: add x' "Opus 5.5"
    expect_refuse $'feat: add \xc3\xa9' "Opus 5.5"
    expect_refuse $'feat: a\nb' "Opus 5.5"
    expect_refuse "" "Opus 5.5"
    expect_refuse 'feat: add x' ""
    expect_refuse 'feat: add x' "   "
    expect_refuse 'feat: add x' $'Opus\nFoo: y'

    before=$(commit_count)
    stage_change
    status=0
    agent-commit 'Opus 5.5' 'feat: add x' 'extra' || status=$?
    [[ $status -eq 64 ]] || { echo "bad usage status: $status"; exit 1; }
    [[ $(commit_count) -eq $before ]] || { echo "committed on usage error"; exit 1; }
    git reset -q

    status=0
    agent-commit || status=$?
    [[ $status -eq 64 ]] || { echo "bad no-arg status: $status"; exit 1; }

    before=$(commit_count)
    if agent-commit "Opus 5.5" 'feat: add x'; then
    	echo "accepted nothing staged"
    	exit 1
    fi
    [[ $(commit_count) -eq $before ]]

    touch $out
  ''
