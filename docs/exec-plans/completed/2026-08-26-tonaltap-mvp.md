# Execution Plan: TonalTap MVP

## Goal

Build a private native menu bar app that estimates BPM and key from Mac system output.

## Current state

The packaged local MVP is implemented and verified on the real menu bar surface.

## Target state

A verified Swift app bundle with deterministic DSP checks, system-audio capture, stable menu output, and maintainable docs.

## Steps

- [x] Research capture APIs, algorithms, models, and licenses.
- [x] Compare native DSP and Core ML architectures.
- [x] Implement domain types, analyzers, capture, runtime, and UI.
- [x] Add tests, packaging, verification, and documentation.
- [x] Complete live permission and song checks on the packaged app.

## Verification

Run `./scripts/verify.sh`, boot `dist/TonalTap.app`, and inspect the real menu bar panel.

## Decisions

Use Core Audio process taps and a native DSP MVP. Keep Core ML adapters as measured follow-up work.

## Open questions

Real-song corpus accuracy and public distribution signing remain open.

## Completion notes

The packaged app captured active system output and displayed a stable `127 BPM`, `C minor`, `5A` result without clipping. Launch-at-login registration and removal were observed through macOS background-task state. No commit was created.
