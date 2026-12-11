{ pkgs, ... }:
pkgs.writeShellApplication {
  name = "agent-commit";
  runtimeInputs = with pkgs; [ git ];
  text = ''
    if [[ $# -ne 2 ]]; then
    	printf 'usage: \033[1m%s \033[35m<model> <subject>\033[0m\n' "$0"
    	exit 64
    fi

    model=$1
    subject=$2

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

    git commit -q -m "$subject" -m "Co-Authored-By: Claude $model <noreply@anthropic.com>"
  '';
}
