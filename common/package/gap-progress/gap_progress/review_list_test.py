import pytest
from gap_progress.review_list import ReviewFile, parse_review_list


def test_parse_root_and_ordered_file_list() -> None:
	review_list = parse_review_list(["/repo", "2", "a.txt", "5", "dir/b.txt"])
	assert review_list.root == "/repo"
	assert review_list.file_list == (
		ReviewFile("a.txt", 2),
		ReviewFile("dir/b.txt", 5),
	)


def test_file_name_with_space_and_digit_kept_verbatim() -> None:
	review_list = parse_review_list(["/repo", "1", "my 2 file.txt"])
	assert review_list.file_list == (ReviewFile("my 2 file.txt", 1),)


def test_root_alone_is_empty_review() -> None:
	assert parse_review_list(["/repo"]).file_list == ()


@pytest.mark.parametrize("argv", [[], ["/repo", "1"], ["/repo", "1", "a", "2"]])
def test_malformed_argv_rejected(argv: list[str]) -> None:
	with pytest.raises(ValueError, match="usage"):
		parse_review_list(argv)


def test_non_numeric_count_rejected() -> None:
	with pytest.raises(ValueError, match="many"):
		parse_review_list(["/repo", "many", "a.txt"])
