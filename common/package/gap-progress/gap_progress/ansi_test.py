from gap_progress.ansi import strip_ansi


def test_color_sequence_removed() -> None:
	assert strip_ansi(b"\x1b[1;34mtext\x1b[m") == b"text"


def test_plain_text_untouched() -> None:
	assert strip_ansi(b"text") == b"text"
