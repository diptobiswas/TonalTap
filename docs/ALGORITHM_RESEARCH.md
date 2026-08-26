# Algorithm research

## Recommended accuracy path

[Beat This](https://github.com/CPJKU/beat_this) is the strongest practical open beat tracker found for this project. The small MIT checkpoint is about 8.1 MB and the [paper](https://arxiv.org/html/2407.21658) reports nearly the full model's accuracy. It consumes a 30-second window and is not a causal sample-by-sample detector.

[Deezer S-KEY](https://github.com/deezer/skey) is the preferred open key model. Its [ICASSP 2025 paper](https://arxiv.org/html/2501.12907) reports supervised state-of-the-art level MIREX results, and its checkpoint is under 1 MB. Official inference uses PyTorch plus an nnAudio VQT frontend over 15-second excerpts.

The production path for both is Core ML conversion plus feature-equivalence and labeled-corpus testing. The app does not bundle either model yet because a small checkpoint does not remove preprocessing, conversion, calibration, or redistribution work.

## Rejected first-version dependencies

[Essentia RhythmExtractor2013](https://essentia.upf.edu/tutorial_rhythm_beatdetection.html) is an established tempo baseline, but its own documentation says the recommended extractor relies on whole-track statistics and is not suited to real-time detection. [Essentia KeyExtractor](https://essentia.upf.edu/reference/std_KeyExtractor.html) is a useful HPCP reference. Essentia's open license is AGPLv3, with proprietary licensing available, so it is not bundled.

libKeyFinder is GPLv3. SoundTouch is LGPL or commercially licensed. The MVP keeps original native DSP behind replaceable analyzer protocols.
