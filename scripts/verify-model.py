#!/usr/bin/env python3
import hashlib
import json
from pathlib import Path

root = Path(__file__).resolve().parents[1]
model_root = root / "Resources" / "Models"
manifest = json.loads((model_root / "model-provenance.json").read_text())
for relative_path, expected in manifest["files"].items():
    path = model_root / relative_path
    actual = hashlib.sha256(path.read_bytes()).hexdigest()
    if actual != expected:
        raise SystemExit(f"model integrity failure: {relative_path}: expected {expected}, got {actual}")
    print(f"verified model resource {relative_path} {actual}")
