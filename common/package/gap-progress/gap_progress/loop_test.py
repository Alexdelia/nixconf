import os
import threading
import time
from collections.abc import Callable

from gap_progress.loop import pump
from gap_progress.stream import Stream


class Fixture:
	def __init__(self) -> None:
		self.read_fd, self.write_fd = os.pipe()
		self.write_list: list[bytes] = []
		self.tick_count = 0
		self.stream = Stream(
			self.write_list.append, lambda: None, lambda i, n: (i + 10, n)
		)
		self.thread = threading.Thread(target=self.run)

	def run(self) -> None:
		pump(self.read_fd, self.stream, self.tick)

	def tick(self) -> None:
		self.tick_count += 1

	def wait_for(self, condition: Callable[[], object]) -> None:
		deadline = time.monotonic() + 5
		while not condition() and time.monotonic() < deadline:
			time.sleep(0.005)

	def close(self) -> None:
		os.close(self.write_fd)
		self.thread.join(timeout=5)
		os.close(self.read_fd)


def test_prompt_written_while_pipe_stays_open() -> None:
	fixture = Fixture()
	fixture.thread.start()
	os.write(fixture.write_fd, b"(1/2) Stage this hunk [y,n]? ")
	fixture.wait_for(lambda: fixture.write_list)
	assert fixture.write_list == [b"(11/2) Stage this hunk [y,n]? "]
	fixture.close()
	assert not fixture.thread.is_alive()


def test_idle_flush_releases_unfinished_tail() -> None:
	fixture = Fixture()
	fixture.thread.start()
	os.write(fixture.write_fd, b"(1/2) Stage this h")
	fixture.wait_for(lambda: fixture.write_list)
	assert fixture.write_list == [b"(1/2) Stage this h"]
	fixture.close()


def test_eof_flushes_tail_and_returns() -> None:
	fixture = Fixture()
	os.write(fixture.write_fd, b"+a\n(1/2) Stage")
	os.close(fixture.write_fd)
	pump(fixture.read_fd, fixture.stream, fixture.tick)
	os.close(fixture.read_fd)
	assert b"".join(fixture.write_list) == b"+a\n(1/2) Stage"
	assert fixture.tick_count >= 1
