#!/usr/bin/env python3
"""Fetch the fixed GiantSteps reliability subset without redistributing audio."""

import concurrent.futures
import hashlib
import json
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
MANIFEST = ROOT / "Tests" / "KeyReliability" / "giantsteps-balanced.json"
DESTINATION = ROOT / ".fixtures" / "key-reliability"


def md5(path: pathlib.Path) -> str:
    digest = hashlib.md5(usedforsecurity=False)
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def fetch(fixture: dict[str, object]) -> str:
    target = DESTINATION / str(fixture["file"])
    expected = str(fixture["md5"])
    if target.exists() and md5(target) == expected:
        return f"verified {fixture['id']}"

    temporary = target.with_suffix(target.suffix + ".download")
    subprocess.run(
        [
            "curl",
            "--fail",
            "--location",
            "--silent",
            "--show-error",
            "--retry",
            "3",
            str(fixture["url"]),
            "--output",
            str(temporary),
        ],
        check=True,
    )
    if md5(temporary) != expected:
        temporary.unlink(missing_ok=True)
        raise RuntimeError(f"checksum mismatch for {fixture['id']}")
    temporary.replace(target)
    return f"fetched {fixture['id']}"


def main() -> int:
    manifest = json.loads(MANIFEST.read_text())
    fixtures = manifest["fixtures"]
    if len(fixtures) != manifest["fixtureCount"]:
        raise RuntimeError("fixture count does not match manifest")
    DESTINATION.mkdir(parents=True, exist_ok=True)
    with concurrent.futures.ThreadPoolExecutor(max_workers=8) as executor:
        for result in executor.map(fetch, fixtures):
            print(result)
    print(f"verified {len(fixtures)} GiantSteps tracks")
    return 0


if __name__ == "__main__":
    sys.exit(main())
