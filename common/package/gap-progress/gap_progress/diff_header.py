from gap_progress.ansi import strip_ansi

DIFF_HEADER = b"diff --git "


def is_diff_header(line: bytes) -> bool:
	return strip_ansi(line).startswith(DIFF_HEADER)
