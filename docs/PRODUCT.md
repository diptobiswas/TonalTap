# Product

TonalTap helps DJs and musicians identify the current tempo and harmonic key without routing audio through a virtual device or uploading a song.

Acceptance criteria:

- Analysis starts with the app. One click pauses or resumes system-output listening.
- The menu label stays compact and shows only stable `BPM · Camelot` results.
- The panel distinguishes idle, warming, silence, permission, error, and stable-result states.
- Standard key, Camelot key, and confidence remain visible. Launch at Login and Quit are available from the compact overflow menu.
- Captured audio never leaves memory or the Mac.
- Key detection waits for a clean 15-second window and is regression-tested without manual listening.

The detector targets Western major or minor music. Multiple simultaneous sources, modulation, short loops, and ambiguous modes can reduce accuracy.
