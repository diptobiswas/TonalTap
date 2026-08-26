# Execution Plan: Key accuracy and closed-loop evaluation

## Goal

Replace the inaccurate key detector and make accuracy changes automatically testable.

## Current state

The native chroma/profile detector reports G minor for the labeled E-flat major S-KEY fixture. It overweights bass and loud passages and samples only part of the capture window.

## Target state

A bundled offline detector runs outside the UI actor. A deterministic 24-key generated corpus and integrity-pinned real recordings produce exact-key and MIREX scores, a JSON report, and a verification gate.

## Steps

- [x] Reproduce the reported inaccuracy on a labeled real recording.
- [x] Identify the failure mechanism in the current detector.
- [x] Add generated and pinned-real evaluation fixtures with machine-readable scoring.
- [x] Integrate and validate the bundled S-KEY Core ML model.
- [x] Move model inference off the main actor and reset stale state correctly.
- [x] Make the evaluation threshold part of repository verification.
- [x] Rebuild and verify the packaged app contains the evaluated engine and model.

## Verification

Run `./scripts/evaluate-key.sh` and `./scripts/verify.sh`. The report must meet the exact and MIREX thresholds and include every expected fixture.

## Decisions

Use labeled audio and generated musical variations as the algorithm regression surface. Manual listening remains only a capture/UI smoke check when those boundaries change.

## Open questions

None for the closed-loop detector. GUI capture/UI smoke verification remains a release-boundary check.

## Completion notes

`scripts/verify.sh` passes. The 78-case gate measures 97.4% exact and 0.983 MIREX: 72/72 generated cases, 2/2 official song windows, and 2/4 short CC0 loop diagnostics exact. The two loop disagreements remain visible as fifth and parallel relationships.
