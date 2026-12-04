from gap_progress.ansi import strip_ansi

QUESTION_END = b"? "


def is_question(tail: bytes) -> bool:
	plain = strip_ansi(tail)
	return plain[:1].isalpha() and plain.endswith(QUESTION_END)
