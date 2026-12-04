import pytest
from gap_progress.diff_header import is_diff_header


def test_plain_header_detected() -> None:
	assert is_diff_header(b"diff --git a/x b/x\n")


def test_colored_header_detected() -> None:
	assert is_diff_header(b"\x1b[1mdiff --git a/x b/x\x1b[m\n")


@pytest.mark.parametrize("line", [b"+diff --git a/x b/x\n", b"index 1..2\n", b"\n"])
def test_non_header_rejected(line: bytes) -> None:
	assert not is_diff_header(line)
