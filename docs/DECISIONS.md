# Decisions

## Core Audio process taps

TonalTap targets macOS 14.2 and uses the public Core Audio process-tap API. This asks for System Audio Recording permission and avoids screen-recording permission, virtual audio drivers, and private APIs.

## S-KEY for musical key

The bass-biased chroma baseline failed a labeled E-flat major recording as G minor. TonalTap now bundles Deezer's MIT-licensed S-KEY model as a small float16 Core ML program. It analyzes normalized 15-second windows at 22.05 kHz and compiles/caches the model locally. Native onset autocorrelation remains the tempo engine.

## Accuracy gate

Generated 24-key variations and checksum-pinned real audio run through the same `SKeyDetector` used by the app. Overall exact and MIREX thresholds, 100% generated cases, and 100% official S-KEY song windows gate verification. Four short CC0 loop clips remain visible as a non-gating diagnostic because two labels are a fifth/parallel away and one clip is under four seconds for a 15-second song model.

## Stable display

Three agreeing analysis passes are required before the menu shows a result. This delays the first value but prevents the menu from flipping among plausible tempos and related keys.

## Local signing identity

Local packages use an explicit identifier-only designated requirement instead of the default binary-hash ad hoc requirement. This keeps identity stable across private rebuilds so macOS can retain System Audio Recording permission. Public distribution must replace it with Developer ID signing.
