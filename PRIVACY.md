# Privacy

TonalTap captures the system audio already playing on the Mac solely to estimate tempo and musical key.

- Audio remains in memory and is discarded as the rolling analysis window advances.
- The app does not use the microphone, save recordings, create user accounts, collect analytics, or send network requests.
- macOS controls System Audio Recording permission. TonalTap cannot listen until the user grants it.
- Launch at Login is optional and can be disabled from the app's overflow menu.

The repository's developer-only key evaluation script downloads checksum-pinned public test fixtures. That script is not part of the app runtime.

Report privacy concerns through the private security-reporting instructions in [SECURITY.md](SECURITY.md).
