import os
import select
from collections.abc import Callable

from gap_progress.stream import Stream

READ_SIZE = 65536
IDLE_FLUSH_SECOND = 0.05
TICK_SECOND = 1.0


def pump(fd: int, stream: Stream, tick: Callable[[], None]) -> None:
	while True:
		timeout = IDLE_FLUSH_SECOND if stream.has_tail() else TICK_SECOND
		ready_list, _, _ = select.select([fd], [], [], timeout)
		if not ready_list:
			stream.flush()
			tick()
			continue
		data = os.read(fd, READ_SIZE)
		if not data:
			stream.flush()
			return
		stream.feed(data)
		tick()
