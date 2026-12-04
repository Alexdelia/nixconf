import contextlib
import subprocess

WAKATIME = "wakatime-cli"
CATEGORY = "code reviewing"
PLUGIN = "gap/1.0"


def spawn_wakatime(entity: str) -> None:
	command = [
		WAKATIME,
		"--entity",
		entity,
		"--category",
		CATEGORY,
		"--plugin",
		PLUGIN,
		"--sync-ai-disabled",
	]
	with contextlib.suppress(OSError):
		subprocess.Popen(
			command,
			stdin=subprocess.DEVNULL,
			stdout=subprocess.DEVNULL,
			stderr=subprocess.DEVNULL,
		)
