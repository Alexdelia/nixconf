from collections.abc import Sequence

NO_FILE = -1


class Progress:
	def __init__(self, hunk_count_list: Sequence[int]) -> None:
		self._hunk_count_list = list(hunk_count_list)
		self._current = NO_FILE

	def next_file(self) -> int:
		self._current += 1
		if self._current == len(self._hunk_count_list):
			self._hunk_count_list.append(0)
		return self._current

	def global_counter(self, index: int, hunk_count: int) -> tuple[int, int]:
		if self._current == NO_FILE:
			return index, hunk_count
		self._hunk_count_list[self._current] = hunk_count
		offset = sum(self._hunk_count_list[: self._current])
		return offset + index, sum(self._hunk_count_list)
