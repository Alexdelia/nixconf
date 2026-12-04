from collections.abc import Callable

INTERVAL_SECOND = 60.0


class Heartbeat:
	def __init__(
		self,
		spawn: Callable[[str], None],
		interval_second: float = INTERVAL_SECOND,
	) -> None:
		self._spawn = spawn
		self._interval_second = interval_second
		self._entity: str | None = None
		self._last_fired = 0.0

	def file_changed(self, entity: str, now: float) -> None:
		self._entity = entity
		self._fire(now)

	def tick(self, now: float) -> None:
		if self._entity is not None and now - self._last_fired >= self._interval_second:
			self._fire(now)

	def _fire(self, now: float) -> None:
		assert self._entity is not None
		self._last_fired = now
		self._spawn(self._entity)
