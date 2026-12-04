from gap_progress.review import Review
from gap_progress.review_list import ReviewFile, ReviewList


class Fixture:
	def __init__(self) -> None:
		self.now = 0.0
		self.fired_list: list[str] = []
		self.review = Review(
			ReviewList("/r", (ReviewFile("a", 1), ReviewFile("b c", 2))),
			self.fired_list.append,
			lambda: self.now,
		)


def test_header_fires_heartbeat_on_next_listed_file() -> None:
	fixture = Fixture()
	fixture.review.on_header()
	fixture.review.on_header()
	assert fixture.fired_list == ["/r/a", "/r/b c"]


def test_header_beyond_list_fires_nothing() -> None:
	fixture = Fixture()
	for _ in range(3):
		fixture.review.on_header()
	assert fixture.fired_list == ["/r/a", "/r/b c"]


def test_tick_uses_clock() -> None:
	fixture = Fixture()
	fixture.review.on_header()
	fixture.now = 61.0
	fixture.review.tick()
	assert fixture.fired_list == ["/r/a", "/r/a"]


def test_global_counter_follows_current_file() -> None:
	fixture = Fixture()
	fixture.review.on_header()
	fixture.review.on_header()
	assert fixture.review.global_counter(2, 2) == (3, 3)
