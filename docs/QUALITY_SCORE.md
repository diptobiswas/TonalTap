# Quality score

Current status is a local MVP.

| Area | Score | Evidence or gap |
|---|---:|---|
| Privacy | 9/10 | System output only, memory only, no network or microphone path. |
| Build and packaging | 8/10 | Deterministic verification and stable local packaging. Developer ID signing and notarization remain. |
| Core correctness | 9/10 | Unit tests plus generated and checksum-pinned real-audio gates run the production detector. |
| Capture resilience | 6/10 | Public tap lifecycle and cleanup exist. Output-device changes and long sessions need stress tests. |
| UX | 8/10 | Idle and live panels were inspected without clipping. More display configurations need review. |
| Accuracy | 8/10 | Closed-loop S-KEY corpus reaches 97.4% exact and 0.983 MIREX; two short CC0 loop diagnostics remain non-exact. |
