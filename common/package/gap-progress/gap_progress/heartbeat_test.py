from gap_progress.heartbeat import Heartbeat


def make_heartbeat() -> tuple[Heartbeat, list[str]]:
	fired_list: list[str] = []
	return Heartbeat(fired_list.append), fired_list


def test_file_change_fires_at_once() -> None:
	heartbeat, fired_list = make_heartbeat()
	heartbeat.file_changed("/r/a", now=100.0)
	assert fired_list == ["/r/a"]


def test_tick_before_interval_does_not_fire() -> None:
	heartbeat, fired_list = make_heartbeat()
	heartbeat.file_changed("/r/a", now=100.0)
	heartbeat.tick(159.9)
	assert fired_list == ["/r/a"]


def test_tick_after_interval_fires_again_then_waits_again() -> None:
	heartbeat, fired_list = make_heartbeat()
	heartbeat.file_changed("/r/a", now=100.0)
	heartbeat.tick(160.0)
	heartbeat.tick(200.0)
	heartbeat.tick(220.0)
	assert fired_list == ["/r/a", "/r/a", "/r/a"]


def test_file_change_fires_even_before_interval() -> None:
	heartbeat, fired_list = make_heartbeat()
	heartbeat.file_changed("/r/a", now=100.0)
	heartbeat.file_changed("/r/b", now=101.0)
	heartbeat.tick(150.0)
	assert fired_list == ["/r/a", "/r/b"]


def test_tick_without_file_does_nothing() -> None:
	heartbeat, fired_list = make_heartbeat()
	heartbeat.tick(1000.0)
	assert fired_list == []
