#!/bin/zsh
set -euo pipefail

repo_dir="${0:A:h:h}"
cd "$repo_dir"
python3 scripts/fetch-key-fixtures.py
swift run -c release TonalTapKeyEval "$@"
