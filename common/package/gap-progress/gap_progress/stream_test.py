from gap_progress.stream import Stream

HEADER = b"diff --git a/x b/x\n"
PROMPT = b"(1/2) Stage this hunk [y,n,q,a,d,s,e,?]? "


class Fixture:
	def __init__(self) -> None:
		self.write_list: list[bytes] = []
		self.header_count = 0
		self.stream = Stream(self.write_list.append, self.on_header, self.shift)

	def on_header(self) -> None:
		self.header_count += 1

	def shift(self, index: int, count: int) -> tuple[int, int]:
		return index + 10, count + 20

	def output(self) -> bytes:
		return b"".join(self.write_list)


def test_complete_lines_written_at_once() -> None:
	fixture = Fixture()
	fixture.stream.feed(b"+a\n+b\n")
	assert fixture.write_list == [b"+a\n+b\n"]


def test_header_counted_and_passed_through() -> None:
	fixture = Fixture()
	fixture.stream.feed(HEADER + b"@@ -1 +1 @@\n")
	assert fixture.header_count == 1
	assert fixture.output() == HEADER + b"@@ -1 +1 @@\n"


def test_colored_header_counted() -> None:
	fixture = Fixture()
	fixture.stream.feed(b"\x1b[1mdiff --git a/x b/x\x1b[m\n")
	assert fixture.header_count == 1


def test_header_split_across_reads_counted_once() -> None:
	fixture = Fixture()
	fixture.stream.feed(b"\x1b[1mdiff --g")
	assert fixture.write_list == []
	fixture.stream.feed(b"it a/x b/x\x1b[m\n")
	assert fixture.header_count == 1
	assert fixture.output() == b"\x1b[1mdiff --git a/x b/x\x1b[m\n"


def test_prompt_without_newline_written_at_once_rewritten() -> None:
	fixture = Fixture()
	fixture.stream.feed(PROMPT)
	assert fixture.write_list == [b"(11/22) Stage this hunk [y,n,q,a,d,s,e,?]? "]
	assert not fixture.stream.has_tail()


def test_colored_prompt_after_lines_in_same_read() -> None:
	fixture = Fixture()
	fixture.stream.feed(b"+a\n\x1b[1;34m" + PROMPT + b"\x1b[m")
	assert fixture.output() == (
		b"+a\n\x1b[1;34m(11/22) Stage this hunk [y,n,q,a,d,s,e,?]? \x1b[m"
	)


def test_prompt_split_across_reads_held_until_complete() -> None:
	fixture = Fixture()
	fixture.stream.feed(b"(1/2) Stage this h")
	assert fixture.write_list == []
	fixture.stream.feed(b"unk [y,n]? ")
	assert fixture.write_list == [b"(11/22) Stage this hunk [y,n]? "]


def test_text_after_prompt_starts_a_new_line() -> None:
	fixture = Fixture()
	fixture.stream.feed(PROMPT)
	fixture.stream.feed(HEADER)
	assert fixture.header_count == 1


def test_tail_that_cannot_be_prompt_written_at_once() -> None:
	fixture = Fixture()
	fixture.stream.feed(b"+partial")
	assert fixture.write_list == [b"+partial"]
	assert not fixture.stream.has_tail()


def test_completion_of_written_partial_line_is_not_a_new_line() -> None:
	fixture = Fixture()
	fixture.stream.feed(b"+diff")
	fixture.stream.feed(b" --git a/x b/x\n")
	assert fixture.header_count == 0
	assert fixture.output() == b"+diff --git a/x b/x\n"


def test_flush_releases_held_tail() -> None:
	fixture = Fixture()
	fixture.stream.feed(b"(1/2) Stage this h")
	assert fixture.stream.has_tail()
	fixture.stream.flush()
	assert fixture.write_list == [b"(1/2) Stage this h"]
	assert not fixture.stream.has_tail()


def test_flush_without_tail_writes_nothing() -> None:
	fixture = Fixture()
	fixture.stream.feed(b"+a\n")
	fixture.stream.flush()
	assert fixture.write_list == [b"+a\n"]


def test_after_idle_flush_rest_of_line_passes_through() -> None:
	fixture = Fixture()
	fixture.stream.feed(b"diff --g")
	fixture.stream.flush()
	fixture.stream.feed(b"it a/x b/x\n")
	assert fixture.output() == b"diff --git a/x b/x\n"
	assert fixture.header_count == 0


def test_content_line_looking_like_prompt_untouched() -> None:
	fixture = Fixture()
	line = b'+ x = b"(1/2) Stage this hunk [y,n]? "\n'
	fixture.stream.feed(line)
	assert fixture.output() == line


def test_content_line_split_after_prompt_lookalike_stays_mid_line() -> None:
	fixture = Fixture()
	fixture.stream.feed(b'+ x = b"(1/2) Stage this hunk [y,n]? ')
	fixture.stream.feed(b"diff --git a/x b/x\n")
	assert fixture.header_count == 0
	assert (
		fixture.output() == b'+ x = b"(1/2) Stage this hunk [y,n]? diff --git a/x b/x\n'
	)


def test_prompt_end_without_counter_is_not_a_prompt() -> None:
	fixture = Fixture()
	fixture.stream.feed(b"+Stage this hunk [y,n]? ")
	fixture.stream.feed(HEADER)
	assert fixture.header_count == 0


def test_prompt_after_question_is_rewritten() -> None:
	fixture = Fixture()
	fixture.stream.feed(b"go to which hunk? ")
	fixture.stream.feed(PROMPT)
	assert fixture.output() == (
		b"go to which hunk? (11/22) Stage this hunk [y,n,q,a,d,s,e,?]? "
	)


def test_question_with_ansi_ends_mid_line_state() -> None:
	fixture = Fixture()
	fixture.stream.feed(b"\x1b[1mgo to which hunk? \x1b[m")
	fixture.stream.feed(PROMPT)
	assert fixture.output().endswith(b"(11/22) Stage this hunk [y,n,q,a,d,s,e,?]? ")


def test_header_after_question_is_counted() -> None:
	fixture = Fixture()
	fixture.stream.feed(b"go to which hunk? ")
	fixture.stream.feed(HEADER)
	assert fixture.header_count == 1
