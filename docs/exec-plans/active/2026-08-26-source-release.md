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
- [ ] Run the full local verification suite and source-readiness audit.
- [ ] Commit and push the scoped repository contents.
- [ ] Wait for hosted CI and publish v0.2.0 without an app attachment.
- [ ] Verify the remote repository and release state.

## Verification

Run `./scripts/verify.sh`, the release audit, hosted GitHub Actions, and remote repository/release queries.

## Decisions

Publish source only. Do not attach the locally signed arm64 app because it lacks Developer ID signing, hardened runtime, notarization, and Gatekeeper acceptance.

## Open questions

None.

## Completion notes

In progress.
