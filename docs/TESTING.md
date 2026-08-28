# Testing

`swift test` covers buffering, concurrent capture writes/reset, fresh-window scheduling, key ambiguity and change tracking, S-KEY label mapping and preprocessing, silence, click tracks at 90, 120, 128, and 150 BPM, Camelot mapping, and stabilization reset.

`swift run TonalTapChecks` repeats the lightweight core contract. `scripts/evaluate-key.sh` keeps the small generated-heavy set as a model-conversion smoke test. `scripts/fetch-key-reliability-fixtures.py` downloads and verifies a fixed 93-track GiantSteps selection; `scripts/evaluate-key-reliability.sh` evaluates 741 complete 15-second windows and reports per-window, vote, and posterior strategies as JSON under `artifacts/key-reliability/`.

The real-song benchmark is the primary accuracy ruler. Its current arithmetic track-posterior result is 54.8% exact, 68.8% top-two exact, and 0.626 MIREX. The production evidence tracker reaches 53.8% primary, 68.8% top-two, and 0.618 MIREX. Its Stable state covers 12.9% of the full corpus at 83.3% exact accuracy.

Threshold selection uses a deterministic split fixed before policy evaluation: 46 development tracks and 47 holdout tracks, with at most two development tracks per key class. At the 0.825 Stable threshold, development wrong definitive outputs fall from 45.7% of all tracks to 4.3%; holdout wrong definitive outputs fall from 44.7% to 0%. Coverage is 15.2% on development and 10.6% on holdout. Report both accuracy and coverage; never report selective accuracy alone.

Manual release checks require the packaged app. Confirm idle, permission, warming, silence, stable results, Stop, Quit, the longest menu label, launch-at-login registration and removal, and relaunch when practical. Test with one source at a time.

Manual checks are reserved for capture and UI boundary changes. Detector accuracy does not require repeated manual listening.
