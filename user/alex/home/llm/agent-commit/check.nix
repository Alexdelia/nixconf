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
    	local subject=$1 expected=$2
    	shift 2
    	local before
    	before=$(commit_count)
    	stage_change
    	env "$@" agent-commit "$subject"
    	[[ $(commit_count) -eq $((before + 1)) ]] || { echo "not committed: $subject"; exit 1; }
    	[[ $(git log -1 --format=%B) == "$expected" ]] || { echo "bad message: $subject"; git log -1 --format=%B; exit 1; }
    }

    expect_commit_two_args() {
    	local model=$1 subject=$2 expected=$3
    	shift 3
    	local before
    	before=$(commit_count)
    	stage_change
    	env "$@" agent-commit "$model" "$subject"
    	[[ $(commit_count) -eq $((before + 1)) ]] || { echo "not committed: $subject"; exit 1; }
    	[[ $(git log -1 --format=%B) == "$expected" ]] || { echo "bad message: $subject"; git log -1 --format=%B; exit 1; }
    }

    expect_refuse() {
    	local subject=$1
    	shift
    	local before
    	before=$(commit_count)
    	stage_change
    	if env "$@" agent-commit "$subject"; then
    		echo "accepted: $subject"
    		exit 1
    	fi
    	[[ $(commit_count) -eq $before ]] || { echo "committed: $subject"; exit 1; }
    	git reset -q
    }

    expect_refuse_two_args() {
    	local model=$1 subject=$2
    	shift 2
    	local before
    	before=$(commit_count)
    	stage_change
    	if env "$@" agent-commit "$model" "$subject"; then
    		echo "accepted: $subject"
    		exit 1
    	fi
    	[[ $(commit_count) -eq $before ]] || { echo "committed: $subject"; exit 1; }
    	git reset -q
    }

    expect_commit_two_args 'Opus 5.5' 'feat(app): add `x.y` probe' \
    	$'feat(app): add `x.y` probe\n\nCo-Authored-By: Opus 5.5'

    expect_commit 'feat: opencode model' \
    	$'feat: opencode model\n\nCo-Authored-By: '"${model.name}"$' <noreply@opencode.ai>' \
    	OPENCODE=1

    expect_commit 'feat: claude code model' \
    	$'feat: claude code model\n\nCo-Authored-By: Opus 5.5 <noreply@anthropic.com>' \
    	CLAUDECODE=1

    expect_commit 'feat: both markers' \
    	$'feat: both markers\n\nCo-Authored-By: Opus 5.5 <noreply@anthropic.com>' \
    	CLAUDECODE=1 OPENCODE=1

    expect_commit 'feat: model from env' \
    	$'feat: model from env\n\nCo-Authored-By: Claude Code <noreply@opencode.ai>' \
    	OPENCODE=1 'AGENT_MODEL=Claude Code'

    expect_commit 'feat: model from env on claude code' \
    	$'feat: model from env on claude code\n\nCo-Authored-By: Opus 5.5 <noreply@anthropic.com>' \
    	CLAUDECODE=1 'AGENT_MODEL=Opus 5.5'

    expect_commit 'feat: empty model falls back' \
    	$'feat: empty model falls back\n\nCo-Authored-By: '"${model.name}"$' <noreply@opencode.ai>' \
    	OPENCODE=1 AGENT_MODEL=

    expect_commit_two_args 'custom model' 'feat: model override with a marker' \
    	$'feat: model override with a marker\n\nCo-Authored-By: custom model <noreply@opencode.ai>' \
    	OPENCODE=1

    stage_change
    before=$(commit_count)
    if agent-commit 'feat: no harness marker'; then
    	echo "accepted no harness marker"
    	exit 1
    fi
    [[ $(commit_count) -eq $before ]] || { echo "committed no harness marker"; exit 1; }
    git reset -q

    expect_commit_two_args 'Opus 5.5' 'fix: `a::b` path' \
    	$'fix: `a::b` path\n\nCo-Authored-By: Opus 5.5'
    expect_commit_two_args 'Opus 5.5' 'dep: nix flake update' \
    	$'dep: nix flake update\n\nCo-Authored-By: Opus 5.5'

    body=$(printf 'x%.0s' $(seq 1 74))
    expect_commit_two_args 'Opus 5.5' "feat: $body" \
    	"feat: $body"$'\n\nCo-Authored-By: Opus 5.5'
    expect_refuse_two_args 'Opus 5.5' "feat: ''${body}y"

    expect_refuse_two_args 'Opus 5.5' 'Feat: x'
    expect_refuse_two_args 'Opus 5.5' 'feat: Add x'
    expect_refuse_two_args 'Opus 5.5' 'feat: add x.'
    expect_refuse_two_args 'Opus 5.5' 'add x'
    expect_refuse_two_args 'Opus 5.5' 'wip: add x'
    expect_refuse_two_args 'Opus 5.5' $'feat: add \xc3\xa9'
    expect_refuse_two_args 'Opus 5.5' $'feat: a\nb'
    expect_refuse_two_args 'Opus 5.5' ""
    expect_refuse_two_args "" 'feat: add x'
    expect_refuse_two_args "   " 'feat: add x'
    expect_refuse_two_args $'Opus\nFoo: y' 'feat: add x'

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
