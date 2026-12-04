import signal
import sys
import time

from gap_progress.loop import pump
from gap_progress.review import Review
from gap_progress.review_list import parse_review_list
from gap_progress.stream import Stream
from gap_progress.wakatime import spawn_wakatime


def write_stdout(data: bytes) -> None:
	sys.stdout.buffer.write(data)
	sys.stdout.buffer.flush()


def main() -> None:
	signal.signal(signal.SIGINT, signal.SIG_IGN)
	try:
		review_list = parse_review_list(sys.argv[1:])
	except ValueError as error:
		raise SystemExit(str(error)) from error
	review = Review(review_list, spawn_wakatime, time.monotonic)
	stream = Stream(write_stdout, review.on_header, review.global_counter)
	pump(sys.stdin.fileno(), stream, review.tick)


if __name__ == "__main__":
	main()
