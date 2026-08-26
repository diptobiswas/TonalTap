#!/bin/zsh
set -euo pipefail

repo_dir="${0:A:h:h}"
cd "$repo_dir"
swift build -c release --product TonalTap
bin_dir="$(swift build -c release --show-bin-path)"
artifact_root="${CODEX_HOME:-$HOME/.codex}/artifacts/tonaltap"
app_dir="$artifact_root/TonalTap.app"
stage_root="$(mktemp -d /tmp/tonaltap-package.XXXXXX)"
stage_app="$stage_root/TonalTap.app"
trap 'rm -rf "$stage_root"' EXIT
mkdir -p "$stage_app/Contents/MacOS" "$stage_app/Contents/Resources"
cp "$bin_dir/TonalTap" "$stage_app/Contents/MacOS/TonalTap"
cp "$repo_dir/Resources/Info.plist" "$stage_app/Contents/Info.plist"
cp "$repo_dir/Resources/TonalTap.icns" "$stage_app/Contents/Resources/TonalTap.icns"
ditto "$repo_dir/Resources/Models" "$stage_app/Contents/Resources/Models"
printf 'APPL????' > "$stage_app/Contents/PkgInfo"
plutil -lint "$stage_app/Contents/Info.plist"
codesign --force --sign - --timestamp=none \
    --requirements "$repo_dir/Resources/TonalTap.requirements" \
    "$stage_app"
codesign --verify --deep --strict --verbose=2 "$stage_app"
test -f "$stage_app/Contents/Resources/Models/SKey15s.mlpackage/Manifest.json"
test -f "$stage_app/Contents/Resources/Models/model-provenance.json"

rm -rf "$app_dir"
mkdir -p "$artifact_root"
ditto --norsrc --noextattr "$stage_app" "$app_dir"
for attempt in {1..5}; do
    find "$app_dir" -exec xattr -c {} \;
    xattr -d com.apple.FinderInfo "$app_dir" 2>/dev/null || true
    xattr -d 'com.apple.fileprovider.fpfs#P' "$app_dir" 2>/dev/null || true
    if codesign --verify --deep --strict --verbose=2 "$app_dir"; then
        break
    fi
    if (( attempt == 5 )); then
        exit 1
    fi
done
mkdir -p "$repo_dir/dist"
rm -rf "$repo_dir/dist/TonalTap.app"
ln -s "$app_dir" "$repo_dir/dist/TonalTap.app"
echo "$app_dir"
