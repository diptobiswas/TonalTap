# TonalTap agent map

TonalTap is a private, local macOS menu bar utility that estimates BPM and musical key from system output.

## Repo map

- `Sources/TonalTapCore` contains domain types, DSP, buffering, and stabilization.
- `Sources/TonalTapAnalysis` contains rolling audio storage and the Core ML key boundary.
- `Sources/TonalTap` contains Core Audio, app lifecycle, launch at login, and SwiftUI.
- `Tests` and `TonalTapChecks` contain deterministic analysis checks.
- `scripts` packages, verifies, installs, and removes the app.

## Commands

```sh
swift test
swift run TonalTapChecks
./scripts/fetch-key-reliability-fixtures.py
./scripts/evaluate-key-reliability.sh
swift build
swift build -c release
./scripts/verify.sh
```

Keep UI free of capture and analysis logic. Keep Core Audio types out of `TonalTapCore`. Never add microphone capture, audio persistence, private APIs, telemetry, or network calls. Key-policy changes must run the fixed real-song evaluator and report accuracy with coverage. Update product and architecture docs when behavior or boundaries change. See [ARCHITECTURE.md](ARCHITECTURE.md), [docs/TESTING.md](docs/TESTING.md), and [WORKFLOW.md](WORKFLOW.md).
