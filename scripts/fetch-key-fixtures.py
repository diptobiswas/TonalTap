#!/usr/bin/env python3
"""Fetch and integrity-check the small, pinned key-evaluation corpus."""

import hashlib
import json
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
MANIFEST = ROOT / "Tests" / "KeyEvaluation" / "fixtures.json"
DESTINATION = ROOT / ".fixtures" / "key-evaluation"


def sha256(path: pathlib.Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def main() -> int:
    manifest = json.loads(MANIFEST.read_text())
    DESTINATION.mkdir(parents=True, exist_ok=True)
    for fixture in manifest["fixtures"]:
        target = DESTINATION / fixture["file"]
        if not target.exists() or sha256(target) != fixture["sha256"]:
            print(f"fetching {fixture['id']}")
            temporary = target.with_suffix(target.suffix + ".download")
            subprocess.run(
                ["curl", "--fail", "--location", "--silent", "--show-error", fixture["url"], "--output", str(temporary)],
                check=True,
            )
            if sha256(temporary) != fixture["sha256"]:
                temporary.unlink(missing_ok=True)
                raise RuntimeError(f"checksum mismatch for {fixture['id']}")
            temporary.replace(target)
        print(f"verified {fixture['id']} {fixture['sha256']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
