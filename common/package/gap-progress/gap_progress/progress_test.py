from gap_progress.progress import Progress


def test_counter_offset_by_previous_files() -> None:
	progress = Progress([2, 3])
	progress.next_file()
	assert progress.global_counter(1, 2) == (1, 5)
	assert progress.global_counter(2, 2) == (2, 5)
	progress.next_file()
	assert progress.global_counter(1, 3) == (3, 5)
	assert progress.global_counter(3, 3) == (5, 5)


def test_split_grows_current_file_and_total() -> None:
	progress = Progress([1, 2])
	progress.next_file()
	assert progress.global_counter(1, 3) == (1, 5)
	progress.next_file()
	assert progress.global_counter(1, 2) == (4, 5)


def test_later_split_shifts_offset_of_following_files() -> None:
	progress = Progress([1, 1, 1])
	progress.next_file()
	progress.global_counter(1, 2)
	progress.next_file()
	assert progress.global_counter(1, 1) == (3, 4)


def test_counter_before_any_header_passes_through() -> None:
	assert Progress([2]).global_counter(1, 2) == (1, 2)


def test_file_beyond_known_list_counts_from_its_own_prompt() -> None:
	progress = Progress([1])
	progress.next_file()
	progress.next_file()
	assert progress.global_counter(1, 2) == (2, 3)
