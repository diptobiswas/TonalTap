# Product

TonalTap helps DJs and musicians identify the current tempo and harmonic key without routing audio through a virtual device or uploading a song.

Acceptance criteria:

- Analysis starts with the app. One click pauses or resumes system-output listening.
- The menu label stays compact and shows only stable `BPM · Camelot` results.
- The panel distinguishes idle, warming, silence, permission, error, Developing, Stable, Ambiguous, and Changing states.
- Standard key and Camelot key remain visible. Ambiguous or changing results show the leading alternative instead of a false confidence label. Launch at Login and Quit are available from the compact overflow menu.
- Captured audio never leaves memory or the Mac.
- Key detection waits for clean, fresh 15-second windows, requires independent agreement before Stable, and is regression-tested without manual listening.
- Stable is intentionally selective. Most difficult tracks show two candidates until accumulated evidence crosses the benchmarked reliability threshold.

The detector targets Western major or minor music. Multiple simultaneous sources, modulation, short loops, and ambiguous modes can reduce accuracy.
