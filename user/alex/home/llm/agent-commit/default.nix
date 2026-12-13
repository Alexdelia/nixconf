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
    	awk '
    		function key_of(line,   i, n, c, sep, qpos, rest, key, fields) {
    			sub(/^[ \t]+/, "", line)
    			sub(/[ \t]+$/, "", line)
    			if (line == "") return ""
    			n = length(line)
    			sep = 0
    			for (i = 1; i <= n; i++) {
    				c = substr(line, i, 1)
    				if (c == "=" || c == ":" || c == "<" || c == ">") {
    					sep = i
    					break
    				}
    			}
    			qpos = index(line, "\"")
    			if (qpos > 0 && (sep == 0 || qpos < sep)) {
    				split(line, fields, /[ \t]+/)
    				if (fields[1] == "ruby" || fields[1] == "source") {
    					key = fields[1]
    				} else {
    					rest = substr(line, qpos + 1)
    					i = index(rest, "\"")
    					key = (i > 0) ? substr(rest, 1, i - 1) : rest
    				}
    			} else if (sep > 0) {
    				key = substr(line, 1, sep - 1)
    			} else {
    				split(line, fields, /[ \t]+/)
    				key = fields[1]
    			}
    			sub(/[ \t]+$/, "", key)
    			gsub(/"/, "", key)
    			sub(/,+$/, "", key)
    			return key
    		}
    		/^[ \t]*#/ { next }
    		FILENAME == ARGV[1] { before[++nb] = $0; next }
    		{ after[++na] = $0 }
    		END {
    			for (i = 1; i <= nb; i++) count[before[i]]++
    			for (i = 1; i <= na; i++) {
    				if (count[after[i]] > 0) count[after[i]]--
    				else added[++nadd] = after[i]
    			}
    			for (line in count) if (count[line] > 0) removed[key_of(line)] = 1
    			for (i = 1; i <= nadd; i++) {
    				key = key_of(added[i])
    				if (key != "" && !(key in removed)) exit 0
    			}
    			exit 1
    		}
    	' <(if [[ -n $1 ]]; then git show "HEAD:$1" 2> /dev/null; fi) <(git show ":$2")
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
    		BEGIN { depth = 0; pending = 0; buffer = ""; ctx[0] = 0; quote = 0; istr = 0 }
    		{
    			code = ""
    			for (i = 1; i <= length($0); i++) {
    				c = substr($0, i, 1)
    				if (istr) {
    					if (c == "\047" && substr($0, i + 1, 1) == "\047") {
    						next_char = substr($0, i + 2, 1)
    						if (next_char == "\047" || next_char == "$" || next_char == "\\") {
    							i += 2
    							continue
    						}
    						istr = 0
    						i++
    					}
    					code = code " "
    					continue
    				}
    				if (quote) {
    					if (c == "\\") { i++; continue }
    					if (c == "\"") quote = 0
    					code = code " "
    					continue
    				}
    				if (c == "\"") { quote = 1; code = code " "; continue }
    				if (c == "\047" && substr($0, i + 1, 1) == "\047") { istr = 1; i++; code = code "  "; continue }
    				if (c == "#") break
    				code = code c
    			}
    			if (code ~ /^[ \t]*inputs[ \t]*=[ \t]*\{/) pending = 1
    			else if (code ~ /^[ \t]*(runtimeInputs|buildInputs|nativeBuildInputs|home\.packages|environment\.systemPackages|extraPackages)[ \t]*=/) pending = 2
    			else if (code ~ /^[ \t]*inputs\./) {
    				name = code
    				sub(/^[ \t]*inputs\./, "", name)
    				sub(/\..*/, "", name)
    				if (name != "") print name
    			}
    			for (i = 1; i <= length(code); i++) {
    				c = substr(code, i, 1)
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
    	local old=$1 target=$2 before="" after added
    	if [[ -n $old ]]; then
    		before=$(git show "HEAD:$old" 2> /dev/null | nix_tokens | sort -u || true)
    	fi
    	after=$(git show ":$target" | nix_tokens | sort -u || true)
    	added=$(comm -13 <(printf '%s\n' "$before") <(printf '%s\n' "$after") | grep -v '^$' || true)
    	[[ -n $added ]]
    }

    addition_check() {
    	local toplevel allow_file status_list st path rest line change old new tracked
    	local -a allow_list=() ban_list=() changes=() added_paths=() hits=()
    	local refused=0 has_head=0 tracked_extensions=""

    	toplevel=$(git rev-parse --show-toplevel)
    	allow_file="$toplevel/agent-allow"

    	if [[ -f $allow_file ]]; then
    		while IFS= read -r line || [[ -n $line ]]; do
    			line=''${line%$'\r'}
    			[[ $line =~ ^[[:space:]]*$ ]] && continue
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
    			A) added_paths+=("$path"); changes+=($'\t'"$path") ;;
    			M | T) changes+=("$path"$'\t'"$path") ;;
    			R*) changes+=("$path"$'\t'"$rest") ;;
    		esac
    	done <<< "$status_list"

    	if git rev-parse --verify -q HEAD > /dev/null; then
    		has_head=1
    	fi

    	if [[ $has_head -eq 1 ]]; then
    		tracked_extensions=$(git ls-tree -r --name-only HEAD | while IFS= read -r tracked; do
    			extension_of "$tracked" || true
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
    		if [[ $has_head -eq 1 ]] && ! grep -Fxq -- "$extension" <<< "$tracked_extensions"; then
    			hits+=("extension .$extension")
    		fi
    	done

    	for change in "''${changes[@]}"; do
    		old=''${change%%$'\t'*}
    		new=''${change#*$'\t'}
    		if is_manifest "$new" && manifest_adds "$old" "$new"; then
    			hits+=("manifest $new")
    		fi
    		if [[ $new == *.nix ]] && flake_adds "$old" "$new"; then
    			hits+=("flake $new")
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
    		local hit_kind=''${1%% *} hit_name=''${1#* } ban_kind ban_name
    		for ban in "''${ban_list[@]}"; do
    			ban_kind=''${ban%% *}
    			ban_name=''${ban#* }
    			[[ $ban_kind == "$hit_kind" ]] || continue
    			if [[ $hit_kind == path ]]; then
    				[[ $hit_name == "$ban_name"* ]] && return 0
    			else
    				[[ $hit_name == "$ban_name" ]] && return 0
    			fi
    		done
    		return 1
    	}

    	while IFS= read -r line; do
    		[[ -n $line ]] || continue
    		if banned "$line"; then
    			printf 'agent-commit: banned addition: %s; remove it or ask the user\n' "$line" >&2
    			refused=1
    		elif ! allowed "$line"; then
    			printf 'agent-commit: unapproved addition: %s; allow with "allow %s" in agent-allow\n' "$line" "$line" >&2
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
