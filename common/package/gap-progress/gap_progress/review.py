from collections.abc import Callable

from gap_progress.heartbeat import Heartbeat
from gap_progress.progress import Progress
from gap_progress.review_list import ReviewList


class Review:
	def __init__(
		self,
		review_list: ReviewList,
		spawn: Callable[[str], None],
		clock: Callable[[], float],
	) -> None:
		self._review_list = review_list
		self._progress = Progress(
			[review_file.hunk_count for review_file in review_list.file_list]
		)
		self._heartbeat = Heartbeat(spawn)
		self._clock = clock

	def on_header(self) -> None:
		index = self._progress.next_file()
		if index < len(self._review_list.file_list):
			path = self._review_list.file_list[index].path
			self._heartbeat.file_changed(
				f"{self._review_list.root}/{path}", self._clock()
			)

	def global_counter(self, index: int, hunk_count: int) -> tuple[int, int]:
		return self._progress.global_counter(index, hunk_count)

	def tick(self) -> None:
		self._heartbeat.tick(self._clock())
