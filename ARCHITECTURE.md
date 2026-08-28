# Architecture

```text
Core Audio process tap
  -> mono AudioFrame
  -> lock-backed rolling AudioWindow
  -> serialized background analysis
     -> native tempo analyzer
     -> S-KEY Core ML key detector every fresh 15 seconds
  -> tempo stabilizer + 24-class key evidence accumulator
  -> AnalysisState
  -> MenuBarExtra and panel
```

`TonalTapCore` is pure Swift domain logic. It owns audio windows, estimates, Camelot mapping, tempo analysis, key-observation scheduling, and the key evidence state machine. `TonalTapAnalysis` owns the lock-backed capture store, 22.05 kHz/15-second preprocessing, and the asynchronous S-KEY Core ML boundary. It exposes normalized 24-class evidence rather than model tensors.

`TonalTap` owns the private global process tap, private aggregate device, lifecycle cleanup, launch at login, analysis scheduling, and views. The capture callback writes directly to the locked store. Tempo updates on the live loop; key inference runs only after another 15 seconds of fresh samples. Two independent agreeing key observations are required for Stable. A sustained disagreement moves through Changing before replacing the displayed key. Silence resets both buffered audio and accumulated evidence so the next result cannot contain old silence or a prior track.

The raw model is bundled and compiled on device. The compiled artifact is cached under the user's Caches directory; audio and predictions remain local. See [docs/DECISIONS.md](docs/DECISIONS.md).
