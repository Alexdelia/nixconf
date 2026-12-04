import pytest
from gap_progress.question import is_question


@pytest.mark.parametrize(
	"tail",
	[
		b"go to which hunk? ",
		b"go to which hunk (<ret> to see more)? ",
		b'Edit again (saying "no" discards!) [y/n]? ',
		b"\x1b[1mgo to which hunk? \x1b[m",
	],
)
def test_question_end_detected(tail: bytes) -> None:
	assert is_question(tail)


@pytest.mark.parametrize(
	"tail",
	[
		b"go to which hunk?",
		b"+added line",
		b'+ x = b"(1/2) Stage this hunk [y,n]? ',
		b"-removed? ",
		b" context? ",
		b"",
	],
)
def test_non_question_rejected(tail: bytes) -> None:
	assert not is_question(tail)
