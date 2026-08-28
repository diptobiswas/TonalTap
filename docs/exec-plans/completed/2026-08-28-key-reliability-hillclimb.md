# Execution Plan: Key reliability hillclimb

## Goal

Make TonalTap materially more trustworthy on real music and stop presenting ambiguous local estimates as certain track keys.

## Current state

The app classifies the latest 15-second window with S-KEY every two seconds. It reduces each 24-class probability vector to one label immediately, then displays a label after three matching top-one votes. The release gate contains 72 generated cases and only six real-audio windows, so its 97.4% exact score does not measure the reported workload.

## Target state

A fixed real-song benchmark measures exact and MIREX accuracy, wrong definitive output rate, coverage, and top-two usefulness. The runtime aggregates 24-class evidence across distinct windows and abstains when evidence is ambiguous. The panel exposes uncertainty without adding a settings dashboard.

## Steps

- [x] Freeze a deterministic, balanced real-song benchmark.
- [x] Record the current detector and runtime-policy baseline.
- [x] Compare raw-window, multi-window posterior, and classical tonal-evidence architectures.
- [x] Choose the smallest architecture that produces a measured gain.
- [x] Add regression tests for aggregation, abstention, and key changes.
- [x] Update the compact panel and inspect it at realistic states.
- [x] Run the full verification pipeline and app-level checks.

## Verification

- `./scripts/evaluate-key-reliability.sh`
- `swift test`
- `./scripts/verify.sh`
- Packaged-app boot and compact-panel inspection

## Decisions

- Optimize real-song reliability rather than the generated-heavy release score.
- Treat a confident wrong answer as more harmful than an honest uncertain state.
- Keep all runtime analysis on device and offline.

## Open questions

- Can a compact DJ-domain model raise Stable coverage without raising the wrong definitive output rate?

## Completion notes

The real-song ruler contains 93 checksum-verified GiantSteps tracks and 741 complete windows. The runtime tracker reaches 53.8% primary and 68.8% top-two exact. The Stable policy reduces development wrong definitive outputs from 45.7% of tracks to 4.3%; the untouched holdout has zero Stable errors at 10.6% coverage. Classical HPCP fusion and simple mode calibration were rejected after they failed to improve the predeclared holdout.

`swift test`, `./scripts/evaluate-key-reliability.sh`, and `./scripts/verify.sh` pass. The packaged app boots, and the 320-point panel evidence was inspected in live Stable states without clipping. No commit was created.
