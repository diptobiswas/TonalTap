# Execution Plan: Public source release

## Goal

Commit TonalTap and publish a trustworthy public v0.2.0 source release.

## Current state

The app is verified locally. No Developer ID identity or notarization credentials are available, so the local app bundle is not suitable as a public download.

## Target state

A public GitHub repository contains the reviewed source, documentation, community files, CI, a version tag, and a source-only GitHub release.

## Steps

- [x] Check the product name and audit release readiness.
- [x] Add license, privacy, security, contribution, changelog, and CI files.
- [x] Run the full local verification suite and source-readiness audit.
- [x] Commit and push the scoped repository contents.
- [x] Wait for hosted CI and publish v0.2.0 without an app attachment.
- [x] Verify the remote repository and release state.

## Verification

Run `./scripts/verify.sh`, the release audit, hosted GitHub Actions, and remote repository/release queries.

## Decisions

Publish source only. Do not attach the locally signed arm64 app because it lacks Developer ID signing, hardened runtime, notarization, and Gatekeeper acceptance.

## Open questions

None.

## Completion notes

Published [v0.2.0](https://github.com/diptobiswas/TonalTap/releases/tag/v0.2.0) at `cb644930a15b5ef95c49a2c3d3bbf13dddcd9b5e`. [Hosted CI](https://github.com/diptobiswas/TonalTap/actions/runs/32988769872) passed model integrity, unit tests, deterministic checks, the key accuracy gate, and the release build. The downloaded source ZIP passed archive integrity checks and contains no build output or downloaded fixtures. GitHub reports the repository as public, the license as MIT, the default branch as main, and private vulnerability reporting as enabled.
