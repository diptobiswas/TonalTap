# Testing

`swift test` covers buffering, concurrent capture writes/reset, S-KEY label mapping and preprocessing, silence, click tracks at 90, 120, 128, and 150 BPM, Camelot mapping, and stabilization reset.

`swift run TonalTapChecks` repeats the lightweight core contract. `scripts/evaluate-key.sh` verifies fixture checksums and gates the model on 78 generated/real cases with JSON output. `scripts/verify.sh` also verifies model integrity, debug/release builds, packaging, plist values, bundled model resources, and the signature.

Manual release checks require the packaged app. Confirm idle, permission, warming, silence, stable results, Stop, Quit, the longest menu label, launch-at-login registration and removal, and relaunch when practical. Test with one source at a time.

Manual checks are reserved for capture and UI boundary changes. Detector accuracy does not require repeated manual listening.
