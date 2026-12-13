out_3=()

pretty_rate_limit \
	"$weekly_rate_limit_used_percent" \
	"$weekly_rate_limit_reset_at" \
	"$((7 * 24 * 60 * 60 * 1000))"
pretty_rate_limit \
	"$small_scope_rate_limit_used_percent" \
	"$small_scope_rate_limit_reset_at" \
	"$((5 * 60 * 60 * 1000))" \
	true

IFS=' '
printf '%b\n%b\n%b\n' "${out_1[*]}" "${out_2[*]}" "${out_3[*]}"
