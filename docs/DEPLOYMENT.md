# Deployment

`scripts/package-app.sh` builds a release executable, copies the plist, icon, raw S-KEY model package, license, and provenance manifest, then applies an explicit local designated requirement for `com.diptobiswas.TonalTap`. Unlike the default ad hoc requirement, it does not include the changing binary hash, allowing macOS to recognize local rebuilds as the same app for System Audio Recording permission. Changing the bundle identifier or requirement requires granting permission once again.

The stable artifact lives under `$CODEX_HOME/artifacts/tonaltap` outside synced Documents storage because file-provider metadata invalidates strict code-signature checks. Core ML compiles the raw model on first use and caches the compiled form in `~/Library/Caches/TonalTap/Models`. The result is suitable for local use, not public distribution.

`scripts/install.sh` installs the exact bundle at `/Applications/TonalTap.app`. The identifier-only local requirement is intentionally limited to this private build; a public release needs Developer ID signing, hardened runtime review, notarization, and verification on a clean Mac. `NSAudioCaptureUsageDescription`, `LSUIElement`, and the 14.2 minimum must remain in the packaged plist.
