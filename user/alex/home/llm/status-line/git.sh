function repo_name() {
	local common
	common="$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" || return 0
	case "${common##*/}" in
	.bare | .git) common="${common%/*}" ;;
	esac
	common="${common##*/}"
	printf '%s' "${common%.git}"
	return 0
}

function remote_branch_suffix() {
	local branch_name="$1"
	local remote_branch_name
	remote_branch_name="$(git for-each-ref --format='%(upstream:lstrip=3)' "refs/heads/$branch_name" 2>/dev/null)" || return 0
	if [[ -n $remote_branch_name && $remote_branch_name != "$branch_name" ]]; then
		printf ':%s' "$remote_branch_name"
	fi
	return 0
}

function git_segment() {
	local repo
	repo="$(repo_name)" || return 0
	if [ -z "$repo" ]; then
		return 0
	fi

	local segment="${GIT_COLOR}${repo}\033[0m"
	local branch_name
	if branch_name="$(git symbolic-ref --quiet --short HEAD 2>/dev/null)"; then
		segment+="\033[2m/\033[0m${GIT_COLOR}${branch_name}$(remote_branch_suffix "$branch_name")\033[0m"
	else
		local commit
		commit="$(git rev-parse --short=7 HEAD 2>/dev/null)" || return 0
		segment+=" ${COMMIT_COLOR}${commit}\033[0m"
	fi

	printf '%s' "$segment"
}
