import pytest
from gap_progress.prompt import (
	is_diff_header,
	is_prompt_complete,
	may_become_line_of_interest,
	rewrite_counter,
)


def shift(index: int, count: int) -> tuple[int, int]:
	return index + 10, count + 20


def test_plain_header_detected() -> None:
	assert is_diff_header(b"diff --git a/x b/x\n")


def test_colored_header_detected() -> None:
	assert is_diff_header(b"\x1b[1mdiff --git a/x b/x\x1b[m\n")


@pytest.mark.parametrize("line", [b"+diff --git a/x b/x\n", b"index 1..2\n", b"\n"])
def test_non_header_rejected(line: bytes) -> None:
	assert not is_diff_header(line)


def test_plain_prompt_rewritten() -> None:
	line = b"(1/2) Stage this hunk [y,n,q,a,d,s,e,?]? "
	assert (
		rewrite_counter(line, shift) == b"(11/22) Stage this hunk [y,n,q,a,d,s,e,?]? "
	)


def test_colored_prompt_keeps_ansi() -> None:
	line = b"\x1b[1;34m(1/2) Stage this hunk [y,n,q,a,d,s,e,?]? \x1b[m"
	assert (
		rewrite_counter(line, shift)
		== b"\x1b[1;34m(11/22) Stage this hunk [y,n,q,a,d,s,e,?]? \x1b[m"
	)


def test_counter_not_at_line_start_untouched() -> None:
	line = b'+ x = b"(1/2) Stage this hunk [y,n]? '
	assert rewrite_counter(line, shift) == line


def test_ansi_between_counter_and_stage_kept() -> None:
	line = b"(1/2) \x1b[1mStage this hunk [y,n]? "
	assert rewrite_counter(line, shift) == b"(11/22) \x1b[1mStage this hunk [y,n]? "


@pytest.mark.parametrize("verb", ["this hunk", "deletion", "addition", "mode change"])
def test_every_stage_prompt_rewritten(verb: str) -> None:
	line = f"(3/4) Stage {verb} [y,n]? ".encode()
	assert rewrite_counter(line, shift) == f"(13/24) Stage {verb} [y,n]? ".encode()


@pytest.mark.parametrize(
	"line",
	[b"(1/2) Unstage this hunk [y,n]? ", b"+(1/2) text\n", b"Stage 1/2\n"],
)
def test_non_stage_line_untouched(line: bytes) -> None:
	assert rewrite_counter(line, shift) == line


def test_prompt_end_detected() -> None:
	assert is_prompt_complete(b"(1/2) Stage this hunk [y,n]? ")
	assert is_prompt_complete(b"\x1b[1;34m(1/2) Stage this hunk [y,n]? \x1b[m")
	assert not is_prompt_complete(b"(1/2) Stage this hunk [y,n")


@pytest.mark.parametrize(
	"tail",
	[
		b"Stage this hunk [y,n]? ",
		b'+ x = b"(1/2) Stage this hunk [y,n]? ',
		b"(1/2) Unstage this hunk [y,n]? ",
	],
)
def test_prompt_end_without_anchored_counter_is_not_a_prompt(tail: bytes) -> None:
	assert not is_prompt_complete(tail)


@pytest.mark.parametrize(
	"tail",
	[
		b"",
		b"(",
		b"(1/2) Sta",
		b"\x1b[1",
		b"\x1b[1m",
		b"diff --g",
		b"\x1b[1mdiff --git a/x",
	],
)
def test_tail_that_may_become_header_or_prompt(tail: bytes) -> None:
	assert may_become_line_of_interest(tail)


@pytest.mark.parametrize("tail", [b"+added line", b"@@ -1 +1 @@", b"index 1..2"])
def test_tail_that_cannot_become_header_or_prompt(tail: bytes) -> None:
	assert not may_become_line_of_interest(tail)
