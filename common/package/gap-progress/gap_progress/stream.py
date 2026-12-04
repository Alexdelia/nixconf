from collections.abc import Callable

from gap_progress.diff_header import is_diff_header
from gap_progress.line_of_interest import may_become_line_of_interest
from gap_progress.prompt_counter import is_prompt_complete, rewrite_counter
from gap_progress.question import is_question

GlobalCounter = Callable[[int, int], tuple[int, int]]


class Stream:
	def __init__(
		self,
		write: Callable[[bytes], None],
		on_header: Callable[[], None],
		global_counter: GlobalCounter,
	) -> None:
		self._write = write
		self._on_header = on_header
		self._global_counter = global_counter
		self._tail = b""
		self._mid_line = False

	def has_tail(self) -> bool:
		return bool(self._tail)

	def feed(self, data: bytes) -> None:
		*line_list, self._tail = (self._tail + data).split(b"\n")
		chunk_list = [self._complete_line(line + b"\n") for line in line_list]
		if self._tail and self._tail_ready():
			chunk_list.append(self._release_tail())
		self._write_all(chunk_list)

	def flush(self) -> None:
		if self._tail:
			self._write_all([self._release_tail()])

	def _tail_ready(self) -> bool:
		return (
			self._mid_line
			or is_prompt_complete(self._tail)
			or not may_become_line_of_interest(self._tail)
		)

	def _release_tail(self) -> bytes:
		tail, self._tail = self._tail, b""
		if self._mid_line:
			return tail
		is_prompt = is_prompt_complete(tail)
		self._mid_line = not (is_prompt or is_question(tail))
		return rewrite_counter(tail, self._global_counter) if is_prompt else tail

	def _complete_line(self, line: bytes) -> bytes:
		if self._mid_line:
			self._mid_line = False
			return line
		if is_diff_header(line):
			self._on_header()
		return line

	def _write_all(self, chunk_list: list[bytes]) -> None:
		if chunk_list:
			self._write(b"".join(chunk_list))
