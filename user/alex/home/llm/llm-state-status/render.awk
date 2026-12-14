function load_goal_name(goal_file,    line, section, number, name, cut) {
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

function widen(column_index, text) {
	if (length(text) > width[column_index]) width[column_index] = length(text)
}

function measure(cell) {
	widen(id_column, cell[id_column])
	widen(status_column, cell[status_column])
	widen(task_column, cell[task_column])
	widen(wait_column, "wait " cell[wait_column])
	widen(question_column, "q" cell[question_column])
}

function format_row(cell) {
	return sprintf("  %-*s  %-*s  %-*s  %-*s  %-10s  %-*s  %s",
		width[id_column], cell[id_column],
		width[status_column], cell[status_column],
		width[task_column], cell[task_column],
		width[wait_column], "wait " cell[wait_column],
		cell[updated_column],
		width[question_column], "q" cell[question_column],
		cell[next_column])
}

BEGIN {
	goal_column = 2
	updated_column = 4
	id_column = 5
	status_column = 6
	task_column = 7
	wait_column = 8
	question_column = 9
	next_column = 10
	usage_column = 11
	load_goal_name(goal_file)
}

{
	row[NR] = $0
	split($0, record, "\t")
	measure(record)
}

END {
	for (row_index = 1; row_index <= NR; row_index++) {
		split(row[row_index], record, "\t")
		if (record[goal_column] "" != previous_goal "") print header(record[goal_column])
		previous_goal = record[goal_column]
		print format_row(record)
		if (record[usage_column] != "") print "    " record[usage_column]
	}
}
