function load_goal_name(goal_file) {
	while ((getline line < goal_file) > 0) {
		if (line ~ /^## /) section = line
		if (section != "## Sub-goal") continue
		if (!match(line, /^[0-9]+\. /)) continue
		number = substr(line, 1, RLENGTH - 2)
		name = substr(line, RLENGTH + 1)
		cut = match(name, /,| \(/)
		if (cut) name = substr(name, 1, cut - 1)
		goal_name[number] = name
	}
}

function header(goal) {
	if (goal == "none") return "none"
	if (goal in goal_name) return goal " " goal_name[goal]
	return goal " (unknown goal)"
}

function widen(column, text) {
	if (length(text) > width[column]) width[column] = length(text)
}

function measure() {
	widen(5, $5)
	widen(6, $6)
	widen(7, $7)
	widen(8, "wait " $8)
	widen(9, "q" $9)
}

function format_row(column) {
	return sprintf("  %-*s  %-*s  %-*s  %-*s  %-10s  %-*s  %s",
		width[5], column[5],
		width[6], column[6],
		width[7], column[7],
		width[8], "wait " column[8],
		column[4],
		width[9], "q" column[9],
		column[10])
}

BEGIN { load_goal_name(goal_file) }

{
	row[NR] = $0
	measure()
}

END {
	for (row_index = 1; row_index <= NR; row_index++) {
		split(row[row_index], column, "\t")
		if (column[2] != previous_goal) print header(column[2])
		previous_goal = column[2]
		print format_row(column)
	}
}
