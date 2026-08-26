# Architecture

```text
Core Audio process tap
  -> mono AudioFrame
  -> lock-backed rolling AudioWindow
  -> serialized background analysis
     -> native tempo analyzer
     -> S-KEY Core ML key detector
  -> ResultStabilizer
  -> AnalysisState
  -> MenuBarExtra and panel
```

`TonalTapCore` is pure Swift domain logic. It owns audio windows, estimates, Camelot mapping, tempo analysis, and stabilization. `TonalTapAnalysis` owns the lock-backed capture store, 22.05 kHz/15-second preprocessing, and the asynchronous S-KEY Core ML boundary. It does not expose model tensors.

`TonalTap` owns the private global process tap, private aggregate device, lifecycle cleanup, launch at login, analysis scheduling, and views. The capture callback writes directly to the locked store. One background loop runs one model inference at a time; only view-ready state crosses to `AppModel` on the main actor. Silence, restart, stop, and analysis failures clear stabilized results.

The raw model is bundled and compiled on device. The compiled artifact is cached under the user's Caches directory; audio and predictions remain local. See [docs/DECISIONS.md](docs/DECISIONS.md).
