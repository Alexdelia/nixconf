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

    email=$(harness_email)
    trailer="Co-Authored-By: $model"
    [[ -z $email ]] || trailer="$trailer <$email>"

    git commit -q -m "$subject" -m "$trailer"
  '';
}
