from gap_progress.ansi import strip_ansi
from gap_progress.diff_header import DIFF_HEADER

ESCAPE = b"\x1b"


def may_become_line_of_interest(tail: bytes) -> bool:
	plain = strip_ansi(tail)
	return DIFF_HEADER.startswith(plain) or plain.startswith(
		(b"(", ESCAPE, DIFF_HEADER)
	)
