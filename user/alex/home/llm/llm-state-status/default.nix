{ pkgs, ... }:
pkgs.writeShellApplication {
  name = "llm-state-status";
  runtimeInputs = with pkgs; [
    gawk
    uutils-coreutils-noprefix
  ];
  text = ''
    root=''${1:-$HOME/p/llm-state}
    tab=$'\t'
    export LC_ALL=C
    shopt -s nullglob

    branch_file_list=("$root"/repo/*/branch/*/progress.md)
    [[ ''${#branch_file_list[@]} -gt 0 ]] || exit 0

    open_question_count() {
    	[[ -f $1 ]] || { echo 0; return; }
    	awk '/^answer:[ \t]*$/ { count++ } END { print count + 0 }' "$1"
    }

    branch_row() {
    	awk -v id="$2" -v open_question="$3" -f ${./branch_row.awk} "$1"
    }

    branch_row_list() {
    	local file relative repo branch
    	for file in "''${branch_file_list[@]}"; do
    		relative=''${file#"$root"/repo/}
    		repo=''${relative%%/*}
    		branch=''${relative#*/branch/}
    		branch=''${branch%%/*}
    		branch_row "$file" "$repo/$branch" "$(open_question_count "''${file%/progress.md}/question.md")"
    	done
    }

    branch_row_list |
    	sort -t "$tab" -k1,1n -k2,2 -k3,3n -k4,4r -k5,5 |
    	awk -F '\t' -v goal_file="$root/goal.md" -f ${./render.awk}

    proposal_list=("$root"/proposal/*.md)
    if [[ ''${#proposal_list[@]} -gt 0 ]]; then
    	printf '\nproposal: %s open\n' "''${#proposal_list[@]}"
    fi
  '';
}
