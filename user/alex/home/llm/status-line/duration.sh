function human_readable_ms() {
	local total_ms="$1"
	local s="$((total_ms / 1000))"

	if ((s >= 3600)); then
		local h="$((s / 3600))"
		if ((h >= 24)); then
			local d="$((h / 24))"
			h="$((h % 24))"
			printf "%d\033[2md\033[0m%d\033[2mh\033[0m" "$d" "$h"
		else
			local m="$(((s % 3600) / 60))"
			printf "%d\033[2mh\033[0m%d\033[2mm" "$h" "$m"
		fi
	elif ((s >= 60)); then
		local m="$((s / 60))"
		s="$((s % 60))"
		printf "%d\033[2mm\033[0m%d\033[2ms\033[0m" "$m" "$s"
	elif ((s >= 1)); then
		printf "%d\033[2ms\033[0m" "$s"
	else
		local ms="$((total_ms % 1000))"
		printf "%d\033[2mms\033[0m" "$ms"
	fi
}
