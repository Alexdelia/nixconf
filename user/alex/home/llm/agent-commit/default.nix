{ pkgs, ... }:
let
  model = import ../opencode-model.nix;
in
pkgs.writeShellApplication {
  name = "agent-commit";
  runtimeInputs = with pkgs; [ git ];
  text = ''
    harness_model() {
    	if [[ -n ''${CLAUDECODE:-} ]]; then
    		printf 'Opus 5.5'
    	elif [[ -n ''${OPENCODE:-} ]]; then
    		printf '${model.name}'
    	else
    		return 1
    	fi
    }

    harness_email() {
    	if [[ -n ''${CLAUDECODE:-} ]]; then
    		printf 'noreply@anthropic.com'
    	elif [[ -n ''${OPENCODE:-} ]]; then
    		printf 'noreply@opencode.ai'
    	fi
    }

    case $# in
    	1)
    		model=''${AGENT_MODEL:-$(harness_model)} || {
    			printf 'agent-commit: no harness marker, set AGENT_MODEL or pass <model> <subject>\n' >&2
    			exit 1
    		}
    		subject=$1
    		;;
    	2)
    		model=$1
    		subject=$2
    		;;
    	*)
    		printf 'usage: \033[1m%s \033[0m[<model>] \033[35m<subject>\033[0m\n' "$0"
    		exit 64
    		;;
    esac

    refuse() {
    	printf 'agent-commit: %s\n' "$1" >&2
    	exit 1
    }

    extension_of() {
    	local base=''${1##*/}
    	[[ $base == *.* && $base != .* ]] || return 1
    	printf '%s\n' "''${base##*.}"
    }

    is_manifest() {
    	local base=''${1##*/}
    	case $base in
    		Cargo.toml|package.json|pyproject.toml|go.mod|Gemfile|composer.json) return 0 ;;
    		requirements*.txt) return 0 ;;
    	esac
    	return 1
    }

    manifest_adds() {
    	git diff --cached -U0 -- "$1" | awk '
    		/^@@/ { minus = 0; next }
    		/^-/ && !/^---/ { minus = 1; next }
    		/^\+/ && !/^\+\+\+/ { if (!minus) found = 1 }
    		END { exit(found ? 0 : 1) }
    	'
    }

    nix_tokens() {
    	awk '
    		function flush(   n, i, a, t) {
    			if (buffer == "") return
    			n = split(buffer, a, /[^A-Za-z0-9_.-]+/)
    			for (i = 1; i <= n; i++) {
    				t = a[i]
    				sub(/^[.-]+/, "", t)
    				sub(/[.-]+$/, "", t)
    				if (t == "" || t == "with" || t == "pkgs" || t == "inherit" || t == "true" || t == "false" || t == "null" || t == "rec" || t == "let" || t == "in") continue
    				print t
    			}
    			buffer = ""
    		}
    		BEGIN { depth = 0; pending = 0; buffer = ""; ctx[0] = 0 }
    		{
    			line = $0
    			sub(/#.*/, "", line)
    			if (line ~ /^[ \t]*inputs[ \t]*=[ \t]*\{/) pending = 1
    			else if (line ~ /^[ \t]*(runtimeInputs|buildInputs|nativeBuildInputs|home\.packages|environment\.systemPackages|extraPackages)[ \t]*=/) pending = 2
    			else if (line ~ /^[ \t]*inputs\./) {
    				name = line
    				sub(/^[ \t]*inputs\./, "", name)
    				sub(/\..*/, "", name)
    				if (name != "") print name
    			}
    			for (i = 1; i <= length(line); i++) {
    				c = substr(line, i, 1)
    				if (c == "{" || c == "[" || c == "(") {
    					depth++
    					if (pending == 1 && c == "{") { ctx[depth] = 1; pending = 0 }
    					else if (pending == 2 && c == "[") { ctx[depth] = 2; pending = 0 }
    					else ctx[depth] = ctx[depth - 1]
    					continue
    				}
    				if (c == "}" || c == "]" || c == ")") {
    					flush()
    					depth--
    					if (depth < 0) depth = 0
    					pending = 0
    					continue
    				}
    				if (ctx[depth] > 0) buffer = buffer c
    				else flush()
    			}
    		}
    		END { flush() }
    	'
    }

    flake_adds() {
    	local before after new
    	before=$(git show "HEAD:$1" 2> /dev/null | nix_tokens | sort -u)
    	after=$(git show ":$1" | nix_tokens | sort -u)
    	new=$(comm -13 <(printf '%s\n' "$before") <(printf '%s\n' "$after") | grep -v '^$' || true)
    	[[ -n $new ]]
    }

    addition_check() {
    	local toplevel allow_file status_list st path rest hit kind name
    	local -a allow_list=() ban_list=() changed_paths=() added_paths=() hits=()
    	local refused=0 has_head=0 tracked_extensions=""

    	toplevel=$(git rev-parse --show-toplevel)
    	allow_file="$toplevel/agent-allow"

    	if [[ -f $allow_file ]]; then
    		while IFS= read -r line; do
    			[[ -z $line ]] && continue
    			[[ $line =~ ^(allow|ban)\ (manifest|flake|extension|path)\ [^[:space:]]+$ ]] \
    				|| refuse "bad agent-allow line: $line"
    			if [[ $line == allow\ * ]]; then
    				allow_list+=("''${line#allow }")
    			else
    				ban_list+=("''${line#ban }")
    			fi
    		done < "$allow_file"
    	fi

    	status_list=$(git diff --cached --name-status -M)
    	while IFS=$'\t' read -r st path rest; do
    		[[ -n $st ]] || continue
    		case $st in
    			A)
    				added_paths+=("$path")
    				changed_paths+=("$path")
    				;;
    			M | T) changed_paths+=("$path") ;;
    			R*) changed_paths+=("$rest") ;;
    		esac
    	done <<< "$status_list"

    	git rev-parse --verify -q HEAD > /dev/null && has_head=1

    	if [[ $has_head -eq 1 ]]; then
    		tracked_extensions=$(git ls-tree -r --name-only HEAD | while IFS= read -r path; do
    			extension_of "$path"
    		done | sort -u)
    	fi

    	local added_path banned_path extension ban
    	for added_path in "''${added_paths[@]}"; do
    		banned_path=0
    		for ban in "''${ban_list[@]}"; do
    			if [[ $ban == path\ * && $added_path == "''${ban#path }"* ]]; then
    				hits+=("path $added_path")
    				banned_path=1
    				break
    			fi
    		done
    		[[ $banned_path -eq 0 ]] || continue
    		extension=$(extension_of "$added_path") || continue
    		[[ -z $tracked_extensions ]] || ! grep -Fxq -- "$extension" <<< "$tracked_extensions" \
    			&& hits+=("extension .$extension")
    	done

    	for path in "''${changed_paths[@]}"; do
    		if is_manifest "$path" && manifest_adds "$path"; then
    			hits+=("manifest $path")
    		fi
    		if [[ $path == *.nix ]] && flake_adds "$path"; then
    			hits+=("flake $path")
    		fi
    	done

    	[[ ''${#hits[@]} -gt 0 ]] || return 0

    	allowed() {
    		local allow
    		for allow in "''${allow_list[@]}"; do
    			[[ $allow == "$1" ]] && return 0
    		done
    		return 1
    	}

    	banned() {
    		local kind=''${1%% *} name=''${1#* } ban_kind ban_name
    		for ban in "''${ban_list[@]}"; do
    			ban_kind=''${ban%% *}
    			ban_name=''${ban#* }
    			[[ $ban_kind == "$kind" ]] || continue
    			[[ $kind == extension && $ban_name == "$name" ]] && return 0
    			[[ $kind == path && $name == "$ban_name"* ]] && return 0
    		done
    		return 1
    	}

    	while IFS= read -r hit; do
    		[[ -n $hit ]] || continue
    		if banned "$hit"; then
    			printf 'agent-commit: banned addition: %s; remove it or ask the user\n' "$hit" >&2
    			refused=1
    		elif ! allowed "$hit"; then
    			printf 'agent-commit: unapproved addition: %s; allow with "allow %s" in agent-allow\n' "$hit" "$hit" >&2
    			refused=1
    		fi
    	done <<< "$(printf '%s\n' "''${hits[@]}" | sort -u)"

    	[[ $refused -eq 0 ]] || exit 1
    }

    commit_type='(feat|fix|refactor|test|doc|docs|chore|dep|perf|build|ci|style)'
    subject_pattern="^$commit_type(\([^)]+\))?: [a-z0-9\`]"
    max_length=80

    [[ $model =~ [^\ ] ]] || refuse "empty model"
    [[ -n $subject ]] || refuse "empty subject"

    export LC_ALL=C
    [[ $model != *[^\ -~]* ]] || refuse "model must be 1 line of printable ascii"
    [[ $subject != *[^\ -~]* ]] || refuse "subject must be 1 line of printable ascii"
    [[ ''${#subject} -le $max_length ]] || refuse "subject over $max_length chars"
    [[ $subject =~ $subject_pattern ]] || refuse "subject must match type(scope): lowercase subject"
    [[ $subject != *. ]] || refuse "subject ends with a period"

    git diff --cached --quiet && refuse "nothing staged"

    addition_check

    email=$(harness_email)
    trailer="Co-Authored-By: $model"
    [[ -z $email ]] || trailer="$trailer <$email>"

    git commit -q -m "$subject" -m "$trailer"
  '';
}
