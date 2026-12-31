# MoveBreak v0.2.0

Universal macOS release (Apple Silicon and Intel, macOS 13+), licensed under MITNC-1.1 (MIT + No Capture).

## Highlights

- **Bilingual English & Simplified Chinese support**: Full UI, guided routines, and bundled guides in both English and Simplified Chinese. Follows macOS system language by default and switches live from the menu bar or Control Panel without restarting or interrupting an active break.
- **Pure English README + Simplified Chinese README**: `README.md` is now fully in English, paired with `README.zh-CN.md`.
- **Configurable intervals, snooze, and delay**: Choose 30 / 45 / 60 / 90 minute reminder intervals, snooze a waiting break card by 5 / 10 / 15 minutes without skipping the routine, or delay the next scheduled reminder by +5 / +10 / +15 / +30 minutes.
- **Smarter timing & wake recovery**: The next full interval begins after completing a break, and sleeping or locking your Mac for 15+ minutes automatically resets to a fresh interval on wake instead of popping up a stale reminder.
- **Polished native macOS UI**: Light and Dark appearance support, active-screen positioning, optional live countdown in the menu bar, live-refreshing Control Panel, a built-in Movement Guide & References window with clickable public links, and a custom app icon (`AppIcon.icns`).
- **Modular codebase & isolated self-tests**: Split into focused Swift modules with `--self-test` and `--smoke-test` running against isolated temporary preferences.

## Privacy & signing

MoveBreak makes no network requests, collects no telemetry, and requires no Accessibility or Screen Recording permissions. Opening a reference link in a browser is always user-initiated.

The app is ad-hoc signed and not Apple-notarized. Review the installation guidance in `README.md` before opening downloaded builds. Verify the universal archive with its accompanying `.sha256` checksum file.
