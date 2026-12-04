from collections.abc import Sequence
from dataclasses import dataclass


@dataclass(frozen=True)
class ReviewFile:
	path: str
	hunk_count: int


@dataclass(frozen=True)
class ReviewList:
	root: str
	file_list: tuple[ReviewFile, ...]


def parse_review_list(argv: Sequence[str]) -> ReviewList:
	if not argv or len(argv) % 2 == 0:
		raise ValueError("usage: gap-progress ROOT COUNT FILE [COUNT FILE ...]")
	root, *pair_list = argv
	file_list = tuple(
		ReviewFile(path=pair_list[i + 1], hunk_count=int(pair_list[i]))
		for i in range(0, len(pair_list), 2)
	)
	return ReviewList(root=root, file_list=file_list)
