function present(key) {
	return field[key] == "" ? "?" : field[key]
}

function goal_order(goal) {
	if (goal == "none") return 1000000
	return goal ~ /^[0-9]+$/ ? goal : 999999
}

function wait_order() {
	return field["wait"] == "user" ? 0 : 1
}

function usage_line(    parts, token_count, wall_minutes, cost, line) {
	if (usage == "") return ""
	split(usage, parts, "\t")
	token_count = parts[1] + 0
	wall_minutes = parts[2] / 60000
	cost = parts[3] + 0
	line = sprintf("usage %d tok  %.1f min", token_count, wall_minutes)
	if (cost != 0) line = line sprintf("  %.2f usd", cost)
	return line
}

BEGIN { OFS = "\t" }

/^---$/ {
	fence++
	if (fence == 2) exit
	next
}

fence == 1 && match($0, /^[a-z]+: ?/) {
	key = substr($0, 1, index($0, ":") - 1)
	value = substr($0, RLENGTH + 1)
	gsub(/\t/, " ", value)
	sub(/[ \r]+$/, "", value)
	field[key] = value
}

END {
	goal = field["goal"] == "" ? "none" : field["goal"]
	print goal_order(goal), goal, wait_order(), present("updated"), id, present("status"), present("task"), present("wait"), open_question, present("next"), usage_line()
}
