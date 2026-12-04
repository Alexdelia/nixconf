import re
from collections.abc import Callable

PROMPT_END = b"]? "
COUNTER = re.compile(
	rb"^((?:\x1b\[[0-9;]*m)*)\((\d+)/(\d+)\) (?=(?:\x1b\[[0-9;]*m)*Stage )"
)


def is_prompt_complete(tail: bytes) -> bool:
	return PROMPT_END in tail and COUNTER.match(tail) is not None


def rewrite_counter(
	line: bytes, rewrite: Callable[[int, int], tuple[int, int]]
) -> bytes:
	def replace(match: re.Match[bytes]) -> bytes:
		index, count = rewrite(int(match[2]), int(match[3]))
		return b"%s(%d/%d) " % (match[1], index, count)

	return COUNTER.sub(replace, line, count=1)
