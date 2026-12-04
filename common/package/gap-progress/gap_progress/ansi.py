import re

ANSI = re.compile(rb"\x1b\[[0-9;]*[A-Za-z]")


def strip_ansi(line: bytes) -> bytes:
	return ANSI.sub(b"", line)
