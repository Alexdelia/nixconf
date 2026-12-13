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

    printf '[package]\nname = "demo"\nversion = "0.1.0"\n' > Cargo.toml
    printf 'version = 1\n' > Cargo.lock
    printf '{\n  inputs = {\n    nixpkgs.url = "github:NixOS/nixpkgs";\n  };\n}\n' > flake.nix
    iq="'''"
    printf '{ pkgs, ... }:\n{\n  home.packages = with pkgs; [\n    git\n    (pkgs.writeShellScript "greet" "echo hello")\n    (pkgs.writeShellScript "hash" "#!''${pkgs.bash}/bin/bash")\n    (pkgs.writeShellScriptBin "ind" %secho hello%s)\n    (pkgs.writeShellScriptBin "mixed" %secho "unterminated%s)\n  ];\n  flag = true;\n}\n' "$iq" "$iq" "$iq" "$iq" > module.nix
    printf '{ pkgs, ... }:\n{\n  x = pkgs.writeShellApplication {\n    name = "x";\n    runtimeInputs = with pkgs; [ git ];\n    text = "";\n  };\n}\n' > tool.nix
    printf 'source "https://rubygems.org"\nruby "3.2.0"\ngem "rails", "7.0.0"\n# gem "puma", "6.0.0"\n' > Gemfile
    printf 'x\n' > notes.txt
    printf 'license\n' > zzlicense
    : > agent-allow
    git add Cargo.toml Cargo.lock flake.nix module.nix tool.nix Gemfile notes.txt zzlicense agent-allow
    git commit -q -m fixtures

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

    expect_addition_refusal() {
    	local subject=$1 expected=$2
    	shift 2
    	local before status
    	before=$(commit_count)
    	status=0
    	env "$@" agent-commit "$subject" 2> "$TMPDIR/stderr" || status=$?
    	[[ $status -eq 1 ]] || { echo "bad addition status: $status $subject"; exit 1; }
    	[[ $(commit_count) -eq $before ]] || { echo "committed: $subject"; exit 1; }
    	[[ $(cat "$TMPDIR/stderr") == "$expected" ]] || {
    		echo "bad stderr: $(cat "$TMPDIR/stderr")"
    		exit 1
    	}
    	git reset -q
    }

    expect_commit_subject() {
    	local subject=$1
    	local before
    	before=$(commit_count)
    	CLAUDECODE=1 agent-commit "$subject"
    	[[ $(commit_count) -eq $((before + 1)) ]] || { echo "not committed: $subject"; exit 1; }
    }

    printf 'serde = "1"\n' >> Cargo.toml
    git add Cargo.toml
    expect_addition_refusal 'feat: add dependency' \
    	'agent-commit: unapproved addition: manifest Cargo.toml; allow with "allow manifest Cargo.toml" in agent-allow' \
    	CLAUDECODE=1
    git checkout -q -- Cargo.toml

    rm -f agent-allow
    printf 'serde = "1"\n' >> Cargo.toml
    git add Cargo.toml
    expect_addition_refusal 'feat: add dependency without an allowlist' \
    	'agent-commit: unapproved addition: manifest Cargo.toml; allow with "allow manifest Cargo.toml" in agent-allow' \
    	CLAUDECODE=1
    git checkout -q -- Cargo.toml agent-allow

    printf 'allow manifest Cargo.toml\n' > agent-allow
    printf 'serde = "1"\n' >> Cargo.toml
    git add Cargo.toml
    expect_commit_subject 'feat: add dependency with allow'
    git checkout -q -- agent-allow

    mkdir -p crate
    printf '[package]\nname = "crate"\n' > crate/Cargo.toml
    git add crate/Cargo.toml
    expect_addition_refusal 'feat: add a nested manifest' \
    	'agent-commit: unapproved addition: manifest crate/Cargo.toml; allow with "allow manifest crate/Cargo.toml" in agent-allow' \
    	CLAUDECODE=1

    printf 'allow manifest crate/Cargo.toml\n' > agent-allow
    git add crate/Cargo.toml
    expect_commit_subject 'feat: add a nested manifest with allow'
    git checkout -q -- agent-allow

    printf 'rand = "0.8"\n' >> Cargo.toml
    git add Cargo.toml
    git commit -q -m 'fixture: add rand'
    sed -i 's/rand = "0.8"/rand = "0.9"/' Cargo.toml
    printf 'reqwest = "0.12"\n' >> Cargo.toml
    git add Cargo.toml
    expect_addition_refusal 'dep: bump rand and add reqwest' \
    	'agent-commit: unapproved addition: manifest Cargo.toml; allow with "allow manifest Cargo.toml" in agent-allow' \
    	CLAUDECODE=1
    git checkout -q -- Cargo.toml

    sed -i 's/rails", "7.0.0"/rails", "7.1.0"/' Gemfile
    printf 'gem "sinatra", "4.0.0"\n' >> Gemfile
    git add Gemfile
    expect_addition_refusal 'dep: bump rails and add sinatra' \
    	'agent-commit: unapproved addition: manifest Gemfile; allow with "allow manifest Gemfile" in agent-allow' \
    	CLAUDECODE=1
    git checkout -q -- Gemfile

    sed -i 's/rails", "7.0.0"/rails", "7.1.0"/' Gemfile
    git add Gemfile
    expect_commit_subject 'dep: bump rails'

    sed -i 's/ruby "3.2.0"/ruby "3.3.0"/' Gemfile
    git add Gemfile
    expect_commit_subject 'dep: bump ruby'

    sed -i 's/^# gem "puma"/gem "puma"/' Gemfile
    git add Gemfile
    expect_addition_refusal 'feat: enable puma' \
    	'agent-commit: unapproved addition: manifest Gemfile; allow with "allow manifest Gemfile" in agent-allow' \
    	CLAUDECODE=1
    git checkout -q -- Gemfile

    printf 'version = 2\n' >> Cargo.lock
    git add Cargo.lock
    expect_commit_subject 'dep: bump lockfile'

    sed -i 's/version = "0.1.0"/version = "0.2.0"/' Cargo.toml
    git add Cargo.toml
    expect_commit_subject 'dep: bump manifest version'

    sed -i '/version = "0.2.0"/d' Cargo.toml
    git add Cargo.toml
    expect_commit_subject 'dep: drop manifest version'

    sed -i 's/^    git$/    git\n    jq/' module.nix
    git add module.nix
    expect_addition_refusal 'feat: add a tool' \
    	'agent-commit: unapproved addition: flake module.nix; allow with "allow flake module.nix" in agent-allow' \
    	CLAUDECODE=1
    git checkout -q -- module.nix

    sed -i 's/\[ git \]/[ git jq ]/' tool.nix
    git add tool.nix
    expect_addition_refusal 'feat: add a runtime tool' \
    	'agent-commit: unapproved addition: flake tool.nix; allow with "allow flake tool.nix" in agent-allow' \
    	CLAUDECODE=1
    git checkout -q -- tool.nix

    sed -i 's/^}$/  foo = true;\n}/' module.nix
    git add module.nix
    expect_commit_subject 'refactor: unrelated nix line'
    git checkout -q -- module.nix

    sed -i 's/"echo hello"/"echo hello world"/' module.nix
    git add module.nix
    expect_commit_subject 'refactor: edit a quoted package string'
    git checkout -q -- module.nix

    sed -i "s/echo hello'''/echo hello world'''/" module.nix
    git add module.nix
    expect_commit_subject 'refactor: edit an indented package string'
    git checkout -q -- module.nix

    sed -i 's/^  flag = true;$/  flag = true;\n  fresh = true;/' module.nix
    git add module.nix
    expect_commit_subject 'feat: add an unrelated module option'
    git checkout -q -- module.nix

    sed -i 's/    nixpkgs.url/    jq.url = "github:jqlang";\n    nixpkgs.url/' flake.nix
    git add flake.nix
    expect_addition_refusal 'feat: add an input' \
    	'agent-commit: unapproved addition: flake flake.nix; allow with "allow flake flake.nix" in agent-allow' \
    	CLAUDECODE=1

    printf 'allow flake flake.nix\n' > agent-allow
    git add flake.nix
    expect_commit_subject 'feat: add an input with allow'
    git checkout -q -- agent-allow

    sed -i 's|github:NixOS/nixpkgs";|github:NixOS/nixpkgs/nixos-25.05";|' flake.nix
    git add flake.nix
    expect_commit_subject 'dep: bump the nixpkgs input'

    printf 'x\n' > sample.ts
    git add sample.ts
    expect_addition_refusal 'feat: add a new language' \
    	'agent-commit: unapproved addition: extension .ts; allow with "allow extension .ts" in agent-allow' \
    	CLAUDECODE=1
    rm -f sample.ts

    printf 'allow extension .ts\n' > agent-allow
    printf 'x\n' > sample.ts
    git add sample.ts
    expect_commit_subject 'feat: add a new language with allow'
    rm -f sample.ts
    git checkout -q -- agent-allow

    printf 'y\n' > other.txt
    git add other.txt
    expect_commit_subject 'docs: add a tracked extension'

    printf 'allow extension .js\nban extension .js\n' > agent-allow
    printf 'x\n' > bad.js
    git add bad.js
    expect_addition_refusal 'feat: add banned extension' \
    	'agent-commit: banned addition: extension .js; remove it or ask the user' \
    	CLAUDECODE=1
    rm -f bad.js

    printf 'ban path secrets/\n' > agent-allow
    mkdir secrets
    printf 'x\n' > secrets/key
    git add secrets/key
    expect_addition_refusal 'feat: add banned path' \
    	'agent-commit: banned addition: path secrets/key; remove it or ask the user' \
    	CLAUDECODE=1
    rm -rf secrets

    printf 'allow manifest Cargo.toml\nban manifest Cargo.toml\n' > agent-allow
    printf 'tokio = "1"\n' >> Cargo.toml
    git add Cargo.toml
    expect_addition_refusal 'feat: add banned manifest' \
    	'agent-commit: banned addition: manifest Cargo.toml; remove it or ask the user' \
    	CLAUDECODE=1
    git checkout -q -- Cargo.toml agent-allow

    printf 'allow flake flake.nix\nban flake flake.nix\n' > agent-allow
    sed -i 's|    nixpkgs.url|    curl.url = "github:curl/curl";\n    nixpkgs.url|' flake.nix
    git add flake.nix
    expect_addition_refusal 'feat: add a banned input' \
    	'agent-commit: banned addition: flake flake.nix; remove it or ask the user' \
    	CLAUDECODE=1
    git checkout -q -- flake.nix agent-allow

    printf 'allow bogus x\n' > agent-allow
    stage_change
    expect_addition_refusal 'feat: bad allow line' \
    	'agent-commit: bad agent-allow line: allow bogus x' \
    	CLAUDECODE=1
    : > agent-allow

    printf '\r\n  \r\nallow extension .rb\r\n' > agent-allow
    printf 'x\n' > blank.rb
    git add blank.rb
    expect_commit_subject 'feat: allow with crlf and blank lines'
    rm -f blank.rb
    : > agent-allow

    printf 'allow extension .go' > agent-allow
    printf 'x\n' > noeol.go
    git add noeol.go
    expect_commit_subject 'feat: allow without a trailing newline'
    rm -f noeol.go
    : > agent-allow

    mkdir "$TMPDIR/unborn"
    cd "$TMPDIR/unborn"
    git init -q -b main
    printf '# readme\n' > README.md
    printf 'echo hi\n' > tool.sh
    git add README.md tool.sh
    CLAUDECODE=1 agent-commit 'feat: first commit'
    [[ $(git rev-list --count HEAD) -eq 1 ]] || { echo "unborn head not committed"; exit 1; }
    cd "$TMPDIR/repo"

    mkdir -p sub config
    git mv Cargo.toml sub/Cargo.toml
    expect_commit_subject 'refactor: move the manifest'
    git mv module.nix config/module.nix
    expect_commit_subject 'refactor: move the module'

    touch $out
  ''
