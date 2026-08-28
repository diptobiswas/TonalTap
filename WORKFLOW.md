# Workflow

Treat task text as product intent, then inspect the current code and docs before editing. Keep changes scoped and preserve the capture, core analysis, runtime, and UI boundaries.

Run `./scripts/verify.sh` for behavior changes. For key-model, aggregation, or threshold changes, also run `./scripts/evaluate-key-reliability.sh` and report selective accuracy with coverage. Add a deterministic regression fixture for analysis bugs when practical. Update docs when commands, permissions, minimum macOS, architecture, or user-visible behavior changes.

Handoffs list changed files, checks and results, known limitations, and uncommitted state. Do not commit without human approval. Linear and Symphony are not configured yet; this file is the activation point when issue orchestration is added.
