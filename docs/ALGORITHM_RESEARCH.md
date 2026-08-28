# Algorithm research

## Recommended accuracy path

[Beat This](https://github.com/CPJKU/beat_this) is the strongest practical open beat tracker found for this project. The small MIT checkpoint is about 8.1 MB and the [paper](https://arxiv.org/html/2407.21658) reports nearly the full model's accuracy. It consumes a 30-second window and is not a causal sample-by-sample detector.

[Deezer S-KEY](https://github.com/deezer/skey) remains the best small, redistributable open key model found. Its [ICASSP 2025 paper](https://arxiv.org/abs/2501.12907) reports 73.2% MIREX on FMAKv2, and its checkpoint is under 1 MB. Official inference uses PyTorch plus an nnAudio VQT frontend over 15-second excerpts. TonalTap bundles an MIT-licensed float16 Core ML conversion.

## 2026 real-song evaluation

The fixed benchmark uses 93 tracks from the official [GiantSteps Key Dataset](https://www.cp.jku.at/datasets/giantsteps/). It contains 741 complete 15-second windows. Production Core ML S-KEY reaches 48.0% exact per window; arithmetic posterior aggregation reaches 54.8% exact and 68.8% top-two per track.

The official upstream PyTorch model also reaches 54.8% exact on these tracks and agrees with the Core ML arithmetic result on 84 of 93 tracks. The conversion is reproducing upstream behavior; S-KEY's domain accuracy is the constraint.

A classical chroma-CQT expert using Krumhansl and Temperley profiles was evaluated on a split fixed before its output was inspected. Mean/median aggregation and S-KEY fusion reduced or failed to improve holdout accuracy. Global mode bias and key-signature pair calibration also failed to produce a durable holdout gain. These paths are rejected for the current runtime.

The production tracker therefore improves the decision architecture rather than pretending to improve the classifier: fresh non-overlapping windows, 24-class aggregation, a selective Stable state, top-two ambiguity, and confirmed key changes. The 0.825 Stable threshold cuts wrong definitive outputs by more than 10× on development and produces no Stable errors on the 47-track holdout, at 10.6% holdout coverage.

## Next model

Higher broad-coverage accuracy needs a compact model trained for DJ and mastered music. The proposed student uses a native VQT/HPCP frontend with separate heads for tonic, mode, ambiguity, global key, and change/modulation. Training should combine [FMAKv2](https://zenodo.org/records/12759100), GiantSteps, and a fresh legally redistributable holdout. A replacement ships only if it improves exact, MIREX, top-two, selective error, latency, and power on the fixed harness.

[MERT](https://github.com/yizhilll/MERT) is Apache-2.0 but is a large music foundation model without an off-the-shelf key head. [Basic Pitch](https://github.com/spotify/basic-pitch) is useful as a possible note/chord auxiliary expert but is optimized for single-instrument transcription. Neither is a small drop-in replacement for S-KEY.

## Rejected first-version dependencies

[Essentia RhythmExtractor2013](https://essentia.upf.edu/tutorial_rhythm_beatdetection.html) is an established tempo baseline, but its own documentation says the recommended extractor relies on whole-track statistics and is not suited to real-time detection. [Essentia KeyExtractor](https://essentia.upf.edu/reference/std_KeyExtractor.html) is a useful HPCP reference. Essentia's open license is AGPLv3, with proprietary licensing available, so it is not bundled.

libKeyFinder is GPLv3. SoundTouch is LGPL or commercially licensed. The MVP keeps original native DSP behind replaceable analyzer protocols.
