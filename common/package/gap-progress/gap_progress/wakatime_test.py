import subprocess
from typing import Any

import pytest
from gap_progress.wakatime import spawn_wakatime


def test_spawns_wakatime_cli_detached_from_stdio(
	monkeypatch: pytest.MonkeyPatch,
) -> None:
	call_list: list[tuple[list[str], dict[str, Any]]] = []
	monkeypatch.setattr(
		subprocess, "Popen", lambda argv, **kwargs: call_list.append((argv, kwargs))
	)
	spawn_wakatime("/r/a.txt")
	assert call_list == [
		(
			[
				"wakatime-cli",
				"--entity",
				"/r/a.txt",
				"--category",
				"code reviewing",
				"--plugin",
				"gap/1.0",
				"--sync-ai-disabled",
			],
			{
				"stdin": subprocess.DEVNULL,
				"stdout": subprocess.DEVNULL,
				"stderr": subprocess.DEVNULL,
			},
		)
	]


def test_missing_binary_ignored(monkeypatch: pytest.MonkeyPatch) -> None:
	def missing(*_args: object, **_kwargs: object) -> None:
		raise FileNotFoundError("wakatime-cli")

	monkeypatch.setattr(subprocess, "Popen", missing)
	spawn_wakatime("/r/a.txt")
