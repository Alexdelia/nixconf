import pytest
from gap_progress.prompt_counter import is_prompt_complete, rewrite_counter


def shift(index: int, count: int) -> tuple[int, int]:
	return index + 10, count + 20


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
