import re
from collections.abc import Callable

ANSI = re.compile(rb"\x1b\[[0-9;]*[A-Za-z]")
DIFF_HEADER = b"diff --git "
PROMPT_END = b"]? "
ESCAPE = b"\x1b"
COUNTER = re.compile(
	rb"^((?:\x1b\[[0-9;]*m)*)\((\d+)/(\d+)\) (?=(?:\x1b\[[0-9;]*m)*Stage )"
)


def strip_ansi(line: bytes) -> bytes:
	return ANSI.sub(b"", line)


def is_diff_header(line: bytes) -> bool:
	return strip_ansi(line).startswith(DIFF_HEADER)


def is_prompt_complete(tail: bytes) -> bool:
	return PROMPT_END in tail and COUNTER.match(tail) is not None


def may_become_line_of_interest(tail: bytes) -> bool:
	plain = strip_ansi(tail)
	return DIFF_HEADER.startswith(plain) or plain.startswith(
		(b"(", ESCAPE, DIFF_HEADER)
	)


def rewrite_counter(
	line: bytes, rewrite: Callable[[int, int], tuple[int, int]]
) -> bytes:
	def replace(match: re.Match[bytes]) -> bytes:
		index, count = rewrite(int(match[2]), int(match[3]))
		return b"%s(%d/%d) " % (match[1], index, count)

	return COUNTER.sub(replace, line, count=1)
