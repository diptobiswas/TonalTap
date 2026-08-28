# Quality score

Current status is a local MVP.

| Area | Score | Evidence or gap |
|---|---:|---|
| Privacy | 9/10 | System output only, memory only, no network or microphone path. |
| Build and packaging | 8/10 | Deterministic verification and stable local packaging. Developer ID signing and notarization remain. |
| Core correctness | 9/10 | Unit tests plus checksum-pinned real-song evaluation run the production detector and evidence tracker. |
| Capture resilience | 6/10 | Public tap lifecycle and cleanup exist. Output-device changes and long sessions need stress tests. |
| UX | 8/10 | Idle and live panels were inspected without clipping. More display configurations need review. |
| Accuracy | 6/10 | The honest 93-track GiantSteps benchmark reaches 53.8% runtime primary, 68.8% top-two, and 0.618 MIREX. Stable is 83.3% exact at 12.9% coverage and achieved the 10× wrong-definitive-output target on development without a holdout error. A stronger trained model remains necessary for broad Stable coverage. |
