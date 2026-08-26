#!/bin/zsh
set -euo pipefail

repo_dir="${0:A:h:h}"
target="/Applications/TonalTap.app"
backup="${TMPDIR:-/tmp}/TonalTap.app.backup.$$"
"$repo_dir/scripts/package-app.sh" >/dev/null
source_app="${CODEX_HOME:-$HOME/.codex}/artifacts/tonaltap/TonalTap.app"
if [[ -e "$target" ]]; then mv "$target" "$backup"; fi
if ! ditto "$source_app" "$target" || ! codesign --verify --deep --strict "$target"; then
    rm -rf "$target"
    if [[ -e "$backup" ]]; then mv "$backup" "$target"; fi
    exit 1
fi
rm -rf "$backup"
open "$target"
echo "Installed $target"
