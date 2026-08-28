# Decisions

## Core Audio process taps

TonalTap targets macOS 14.2 and uses the public Core Audio process-tap API. This asks for System Audio Recording permission and avoids screen-recording permission, virtual audio drivers, and private APIs.

## S-KEY for musical key

The bass-biased chroma baseline failed a labeled E-flat major recording as G minor. TonalTap now bundles Deezer's MIT-licensed S-KEY model as a small float16 Core ML program. It analyzes normalized 15-second windows at 22.05 kHz and compiles/caches the model locally. Native onset autocorrelation remains the tempo engine.

## Accuracy gate

The old 78-case suite is a conversion smoke test because 72 cases are variants of one generated progression. The primary reliability benchmark is a fixed, key-balanced selection of 93 checksum-verified GiantSteps tracks. It evaluates 741 complete windows and whole-track aggregation without a manual listening pass.

## Full-posterior evidence tracking

The app keeps all 24 S-KEY probabilities instead of hard-voting top-one labels every two seconds. Key observations use fresh 15-second sample intervals. One observation is Developing; later observations remain Ambiguous until accumulated evidence reaches 0.825. Two consecutive conflicting observations confirm a key change. Raw S-KEY probability is not shown as calibrated confidence.

Arithmetic posterior aggregation improved the GiantSteps exact result from 48.0% per window to 54.8% per track and top-two accuracy from 58.8% to 68.8%. The production tracker reaches 53.8% primary and 68.8% top-two. The 0.825 Stable threshold was selected on the development split to reduce wrong definitive outputs by more than 10×; the untouched holdout had zero wrong Stable outputs at 10.6% coverage. An official PyTorch S-KEY run produced the same 54.8% arithmetic result and agreed with the Core ML aggregate on 84 of 93 tracks, so conversion is not the limiting error. A classical chroma/HPCP expert and simple mode calibration both failed to improve a predeclared holdout and were rejected.

## Future model architecture

Material raw-accuracy improvement requires a separately trained, DJ-domain model rather than another display threshold. The candidate architecture uses a native VQT/HPCP frontend with compact heads for tonic, mode, ambiguity, global key, and key change, trained on public key datasets and evaluated on a fresh held-out corpus. It is not part of the current runtime until it beats the fixed benchmark and satisfies licensing and latency constraints.

## Local signing identity

Local packages use an explicit identifier-only designated requirement instead of the default binary-hash ad hoc requirement. This keeps identity stable across private rebuilds so macOS can retain System Audio Recording permission. Public distribution must replace it with Developer ID signing.
