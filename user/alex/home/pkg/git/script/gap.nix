{ pkgs, ... }:
pkgs.writeShellApplication {
  name = "gap";
  runtimeInputs = with pkgs; [
    git
    wakatime-cli
    gap-progress
  ];
  text = ''
    if [[ $# -eq 0 ]]; then
    	git add --intent-to-add .
    else
    	git add --intent-to-add "$@"
    fi

    root=$(git rev-parse --show-toplevel)

    mapfile -d "" -t changed_file_list < <(git diff -z --name-only --no-ext-diff -O/dev/null -- "$@")

    pathspec_list=()
    review_arg_list=()
    for file in "''${changed_file_list[@]}"; do
    	hunk_count=$(git diff --no-color --no-ext-diff --no-textconv -- ":(top,literal)$file" | grep -cE '^(@@|old mode )' || true)
    	if [[ $hunk_count -gt 0 ]]; then
    		pathspec_list+=(":(top,literal)$file")
    		review_arg_list+=("$hunk_count" "$file")
    	fi
    done

    if [[ ''${#pathspec_list[@]} -gt 0 ]]; then
    	GIT_EDITOR="$(git var GIT_EDITOR) >/dev/tty" git -c color.ui=always add -p -- "''${pathspec_list[@]}" |
    		gap-progress "$root" "''${review_arg_list[@]}"
    fi

    git status --short

    printf "\n\033[3mun-add:\033[0m\t\033[1;38;2;232;77;49mgit\033[39m restore \033[2m--staged\033[0m \033[1;35m<path>\033[0m\n\033[3m    or:\033[0m\t\033[1;38;2;232;77;49mg\033[39mr\033[2ms \033[35m[path]\033[0m\n"
  '';
}
