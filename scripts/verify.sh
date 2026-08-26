#!/bin/zsh
set -euo pipefail

repo_dir="${0:A:h:h}"
cd "$repo_dir"
python3 scripts/verify-model.py
swift test
swift run TonalTapChecks
"$repo_dir/scripts/evaluate-key.sh"
swift build
swift build -c release
"$repo_dir/scripts/package-app.sh"
app_dir="${CODEX_HOME:-$HOME/.codex}/artifacts/tonaltap/TonalTap.app"
test "$(plutil -extract LSUIElement raw "$app_dir/Contents/Info.plist")" = "true"
test "$(plutil -extract LSMinimumSystemVersion raw "$app_dir/Contents/Info.plist")" = "14.2"
test -n "$(plutil -extract NSAudioCaptureUsageDescription raw "$app_dir/Contents/Info.plist")"
test -f "$app_dir/Contents/Resources/Models/SKey15s.mlpackage/Manifest.json"
test -f "$app_dir/Contents/Resources/Models/model-provenance.json"
codesign --verify --deep --strict --verbose=2 "$app_dir"
codesign -d -r- "$app_dir" 2>&1 | grep 'designated => identifier "com.diptobiswas.TonalTap"' >/dev/null
echo "TonalTap verification passed"
