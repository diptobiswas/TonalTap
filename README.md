# TonalTap

[![CI](https://github.com/diptobiswas/TonalTap/actions/workflows/ci.yml/badge.svg)](https://github.com/diptobiswas/TonalTap/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

TonalTap listens to the audio already playing on your Mac and shows a rolling BPM, musical key, and Camelot code in the menu bar. Audio stays in memory. The app has no microphone capture, recording files, telemetry, or network traffic.

![TonalTap showing a compact live BPM and key result](docs/images/compact-panel.png)

## Release status

The current GitHub release is **source only**. Public direct-download binaries require Developer ID signing, hardened runtime, Apple notarization, and Gatekeeper verification. The locally packaged app is intended for the person who builds it on that Mac.

## Requirements

- macOS 14.2 or newer.
- Apple silicon or Intel Mac supported by Swift 6.
- System Audio Recording permission when detection starts.

## Build and run

```sh
swift build
swift run TonalTap
```

For the real permission identity and launch-at-login behavior, package and launch the app bundle.

```sh
./scripts/package-app.sh
open "${CODEX_HOME:-$HOME/.codex}/artifacts/tonaltap/TonalTap.app"
```

## Verify

```sh
./scripts/verify.sh
```

The script runs unit checks, the standalone deterministic fixture check, the key accuracy gate, debug and release builds, bundle validation, and strict local-signature verification.

Key accuracy is a closed-loop gate: `./scripts/evaluate-key.sh` fetches checksum-pinned public fixtures, generates 72 deterministic musical cases, runs the same bundled S-KEY Core ML detector as the app, and writes `artifacts/key-evaluation/report.json`. No manual listening is required for detector changes.

## Install

```sh
./scripts/install.sh
```

Use `./scripts/uninstall.sh` to remove only `/Applications/TonalTap.app` and its launch-at-login registration. See [ARCHITECTURE.md](ARCHITECTURE.md) and [docs/ALGORITHM_RESEARCH.md](docs/ALGORITHM_RESEARCH.md).

## Privacy and license

TonalTap performs analysis locally and does not save or upload captured audio. See [PRIVACY.md](PRIVACY.md) for the complete statement. The source is available under the [MIT License](LICENSE); the bundled S-KEY model retains its upstream MIT notice in `Resources/Models/SKEY-LICENSE.txt`.
