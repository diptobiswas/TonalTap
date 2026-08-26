# Tech debt tracker

- Benchmark native analyzers against labeled EDM, pop, hip-hop, jazz, and acoustic excerpts.
- Prototype Core ML conversion for Beat This small and S-KEY, then compare accuracy, latency, memory, and battery use.
- Move audio-frame transfer to a preallocated real-time ring if profiling shows allocation pressure in the IOProc.
- Stress output-device changes, sleep and wake, permission revocation, and multi-hour capture.
- Add Developer ID signing, hardened runtime, notarization, and clean-machine artifact verification before publishing a direct-download binary.
