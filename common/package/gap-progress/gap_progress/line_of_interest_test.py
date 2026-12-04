import pytest
from gap_progress.line_of_interest import may_become_line_of_interest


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
