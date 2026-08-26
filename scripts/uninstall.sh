#!/bin/zsh
set -euo pipefail

target="/Applications/TonalTap.app"
osascript -e 'tell application id "com.diptobiswas.TonalTap" to quit' 2>/dev/null || true
if [[ -x "$target/Contents/MacOS/TonalTap" ]]; then
    "$target/Contents/MacOS/TonalTap" --unregister-launch-at-login || true
fi
rm -rf "$target"
echo "Removed $target and its launch-at-login registration."
