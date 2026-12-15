{ pkgs, ... }:
pkgs.writeShellApplication {
  name = "llm-state-status";
  runtimeInputs = with pkgs; [
    gawk
    jaq
    uutils-coreutils-noprefix
  ];
  excludeShellChecks = [ "SC2016" ];
  text = ''
    root=''${1:-$HOME/p/llm-state}
    tab=$'\t'
    goal_wait_updated_id_key=('-k1,1n' '-k2,2' '-k3,3n' '-k4,4r' '-k5,5')
    export LC_ALL=C
    shopt -s nullglob

    [[ -d $root ]] || { echo "llm-state-status: no such directory: $root" >&2; exit 1; }

    branch_file_list=("$root"/repo/*/branch/*/progress.md)

    open_question_count() {
    	[[ -f $1 ]] || { echo 0; return; }
    	awk '/^answer:[ \t]*$/ { count++ } END { print count + 0 }' "$1"
    }

    usage_summary() {
    	local file_list=("$root"/usage/*/*.jsonl)
    	[[ ''${#file_list[@]} -gt 0 ]] || return 0
    	gawk '1' "''${file_list[@]}" | jaq -s -r --arg plan "$1" '
    		[.[] | select(.plan == $plan)] as $plan_line_list
    		| if ($plan_line_list | length) == 0 then empty
    			else [
    				($plan_line_list | map((.input_tokens // 0) + (.cache_write_tokens // 0) + (.cache_read_tokens // 0) + (.output_tokens // 0)) | add // 0),
    				($plan_line_list | map(.wall_ms // 0) | add // 0),
    				($plan_line_list | map(.cost_usd // 0) | add // 0)
    			] | @tsv
    			end
    	'
    }

    branch_row() {
    	awk -v id="$2" -v open_question="$3" -v usage="$4" -f ${./branch_row.awk} "$1"
    }

    branch_row_list() {
    	local file relative repo branch usage
    	for file in "''${branch_file_list[@]}"; do
    		relative=''${file#"$root"/repo/}
    		repo=''${relative%%/*}
    		branch=''${relative#*/branch/}
    		branch=''${branch%%/*}
    		usage=$(usage_summary "$repo/$branch")
    		branch_row "$file" "$repo/$branch" "$(open_question_count "''${file%/progress.md}/question.md")" "$usage"
    	done
    }

    branch_row_list |
    	sort -t "$tab" "''${goal_wait_updated_id_key[@]}" |
    	awk -F '\t' -v goal_file="$root/goal.md" -f ${./render.awk}

    proposal_list=("$root"/proposal/*.md)
    if [[ ''${#proposal_list[@]} -gt 0 ]]; then
    	if [[ ''${#branch_file_list[@]} -gt 0 ]]; then printf '\n'; fi
    	printf 'proposal: %s open\n' "''${#proposal_list[@]}"
    fi
  '';
}
